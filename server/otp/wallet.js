import { settleRidePayment } from "./ridepay.js";
import crypto from "node:crypto";
import * as dp from "./digitalpaye.js";

const MIN = 1000;
const MAX = 200000;

export default function mountWallet(app, { admin, db }) {
  const FieldValue = admin.firestore.FieldValue;

  const wrap = (fn) => (req, res, next) =>
    Promise.resolve(fn(req, res, next)).catch((e) => {
      console.error("wallet error:", e.message);
      if (!res.headersSent) res.status(500).json({ error: "server" });
    });
  const post = (path, ...hs) => app.post(path, ...hs.map(wrap));

  async function auth(req, res, next) {
    const m = (req.headers.authorization || "").match(/^Bearer (.+)$/);
    if (!m) return res.status(401).json({ error: "unauthenticated" });
    try {
      req.uid = (await admin.auth().verifyIdToken(m[1])).uid;
      next();
    } catch {
      res.status(401).json({ error: "unauthenticated" });
    }
  }

  // Crédite le solde uniquement si DigitalPaye confirme le paiement. Idempotent.
  async function creditIfPaid(id) {
    const ref = db.collection("rechargeRequests").doc(id);
    const snap = await ref.get();
    if (!snap.exists) return "unknown";
    const r = snap.data();
    if (r.status !== "pending") return r.status;
    if (!r.providerRef) return "pending";

    const t = await dp.retrieve(r.providerRef);
    if (t.state === "pending") return "pending";
    if (t.state === "failed") {
      await ref.update({ status: "failed", providerStatus: t.rawStatus });
      return "failed";
    }
    if (t.amount != null && t.amount !== r.amount) {
      await ref.update({ status: "review", note: `montant reçu ${t.amount}` });
      return "review";
    }

    const dRef = db.collection("drivers").doc(r.uid);
    await db.runTransaction(async (tx) => {
      const [rs, ds] = await Promise.all([tx.get(ref), tx.get(dRef)]);
      if (rs.data().status !== "pending" || !ds.exists) return;
      const nb = (Number(ds.data().walletBalance) || 0) + r.amount;
      tx.update(dRef, { walletBalance: nb, lastWalletUpdate: FieldValue.serverTimestamp() });
      tx.set(dRef.collection("walletTransactions").doc(id), {
        type: "credit",
        amount: r.amount,
        source: r.walletSource,
        description: `Recharge ${r.label}`,
        balanceAfter: nb,
        createdAt: FieldValue.serverTimestamp(),
      });
      tx.update(ref, { status: "credited", creditedAt: FieldValue.serverTimestamp() });
    });
    return "credited";
  }

  post("/wallet/recharge", auth, async (req, res) => {
    const { amount, operator, phone, otp } = req.body || {};
    const op = dp.OPERATORS[operator];
    if (!op) return res.status(400).json({ error: "invalid_operator" });
    const amt = Number(amount);
    if (!Number.isInteger(amt) || amt < MIN || amt > MAX)
      return res.status(400).json({ error: "invalid_amount" });
    const ph = String(phone || "").replace(/\D/g, "");
    if (!/^\d{10}$/.test(ph)) return res.status(400).json({ error: "invalid_phone" });
    if (op.needsOtp && !/^\d{4}$/.test(String(otp || "")))
      return res.status(400).json({ error: "otp_required" });

    const dSnap = await db.collection("drivers").doc(req.uid).get();
    if (!dSnap.exists) return res.status(403).json({ error: "not_a_driver" });
    const d = dSnap.data();

    const pend = await db.collection("rechargeRequests")
      .where("uid", "==", req.uid).where("status", "==", "pending").limit(20).get();
    const fresh = pend.docs.filter((x) => {
      const t = x.data().createdAt;
      return t && t.toMillis() > Date.now() - 30 * 60 * 1000;
    });
    if (fresh.length >= 3) return res.status(429).json({ error: "too_many_pending" });

    const ref = db.collection("rechargeRequests").doc();
    await ref.set({
      uid: req.uid, amount: amt, operator, walletSource: op.source, label: op.label,
      status: "pending", createdAt: FieldValue.serverTimestamp(),
    });
    try {
      const c = await dp.collect({
        amount: amt,
        currency: "XOF",
        operator_code: op.code,
        country: "CI",
        external_ref: ref.id,
        payer: {
          phone: ph,
          first_name: d.firstName || "Chauffeur",
          last_name: d.lastName || "Luxora",
          ...(d.email ? { email: String(d.email) } : {}),
        },
        ...(op.needsOtp ? { otp: String(otp) } : {}),
        note: "Recharge portefeuille Luxora Driver",
        metadata: { uid: req.uid, purpose: "wallet_recharge" },
      });
      await ref.update({ providerRef: c.reference, providerStatus: c.status || null });
      res.json({ id: ref.id, status: "pending", ...(c.url ? { url: c.url } : {}) });
    } catch (e) {
      console.error("collect failed:", e.status || "", e.message);
      await ref.update({ status: "failed", error: String(e.detail || e.message).slice(0, 200) });
      res.status(502).json({ error: "provider_error" });
    }
  });

  post("/wallet/recharge/:id/check", auth, async (req, res) => {
    const snap = await db.collection("rechargeRequests").doc(req.params.id).get();
    if (!snap.exists || snap.data().uid !== req.uid)
      return res.status(404).json({ error: "not_found" });
    try {
      res.json({ status: await creditIfPaid(req.params.id) });
    } catch (e) {
      console.error("check failed:", e.message);
      res.json({ status: "pending" });
    }
  });

  // Webhook : on n'utilise que l'identifiant, le statut est relu chez DigitalPaye.
  post("/webhooks/digitalpaye", async (req, res) => {
    const expected = process.env.DIGITALPAYE_WEBHOOK_TOKEN || "";
    const got = String(req.query.t || "");
    const a = Buffer.from(got), b = Buffer.from(expected);
    if (!expected || a.length !== b.length || !crypto.timingSafeEqual(a, b))
      return res.status(401).end();
    const body = req.body || {};
    try {
      let id = (body.data && body.data.external_ref) || body.external_ref;
      const pref = (body.data && body.data.reference) || body.reference;
      if (!id && pref) {
        const q = await db.collection("rechargeRequests")
          .where("providerRef", "==", String(pref)).limit(1).get();
        if (!q.empty) id = q.docs[0].id;
          else {
            const q2 = await db.collection("ridePayments").where("providerRef", "==", String(pref)).limit(1).get();
            if (!q2.empty) id = "ride_" + q2.docs[0].id;
          }
      }
      if (!id) return res.status(200).end();
      if (String(id).startsWith("ride_")) await settleRidePayment(String(id).slice(5));
      else await creditIfPaid(String(id));
      res.status(200).end();
    } catch (e) {
      console.error("webhook failed:", e.message);
      res.status(500).end();
    }
  });
}
