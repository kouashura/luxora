import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";

const dir = path.dirname(fileURLToPath(import.meta.url));
const MIN = 500;
const MAX = Number(process.env.AGENT_MAX_AMOUNT || 100000);

export default function mountAgent(app, { admin, db }) {
  const FV = admin.firestore.FieldValue;
  const wrap = (fn) => async (req, res) => {
    try { await fn(req, res); }
    catch (e) {
      const code = e && e.httpCode ? e.httpCode : 500;
      if (code === 500) console.error("agent:", e);
      res.status(code).json({ error: code === 500 ? "Erreur serveur." : e.message });
    }
  };
  const fail = (code, msg) => Object.assign(new Error(msg), { httpCode: code });

  app.get("/agent", (_req, res) => {
    res.set({ "Cache-Control": "no-store", "X-Frame-Options": "DENY" })
      .type("html").send(fs.readFileSync(path.join(dir, "agent.html"), "utf8"));
  });

  app.post("/agent/login", wrap(async (req, res) => {
    const key = process.env.FIREBASE_WEB_API_KEY;
    if (!key) throw fail(500, "Serveur non configuré.");
    const { email, password } = req.body || {};
    if (!email || !password) throw fail(400, "Email et mot de passe requis.");
    const r = await fetch(
      "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=" + key,
      { method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email, password, returnSecureToken: true }) });
    const d = await r.json();
    if (!r.ok) {
      const code = String((d && d.error && d.error.message) || "");
      console.error("agent/login firebase:", r.status, code);
      if (/API_KEY|BLOCKED|OPERATION_NOT_ALLOWED|PROJECT/i.test(code))
        throw fail(500, "Configuration Firebase : " + code.slice(0, 80));
      throw fail(401, "Email ou mot de passe incorrect.");
    }
    const snap = await db.collection("agents").doc(d.localId).get();
    if (!snap.exists || snap.data().active !== true)
      throw fail(403, "Ce compte n'est pas autorisé comme agent.");
    res.json({ idToken: d.idToken, name: snap.data().name || email });
  }));

  const auth = async (req, res, next) => {
    try {
      const h = req.headers.authorization || "";
      if (!h.startsWith("Bearer ")) return res.status(401).json({ error: "Non connecté." });
      const dec = await admin.auth().verifyIdToken(h.slice(7));
      const snap = await db.collection("agents").doc(dec.uid).get();
      if (!snap.exists || snap.data().active !== true)
        return res.status(403).json({ error: "Accès refusé." });
      req.agent = { uid: dec.uid, name: snap.data().name || dec.email || dec.uid };
      next();
    } catch (_) { res.status(401).json({ error: "Session expirée." }); }
  };

  const variants = (p) => {
    const d = String(p || "").replace(/\D/g, "");
    const l = d.slice(-10);
    if (l.length < 8) return [];
    return [...new Set([l, "225" + l, "+225" + l, d, "+" + d])];
  };
  const nameOf = (d) => d.fullName || d.name ||
    [d.firstName, d.lastName].filter(Boolean).join(" ") || "Chauffeur";

  const card = (id, d) => ({ id, name: nameOf(d), phone: d.phoneNumber || d.phone || "",
    vehicle: [d.vehicleBrand, d.vehicleModel].filter(Boolean).join(" "),
    plate: d.vehiclePlate || "", balance: Number(d.walletBalance) || 0 });
  const norm = (x) => String(x || "").toLowerCase().replace(/[^a-z0-9]/g, "");

  app.get("/agent/drivers", auth, wrap(async (req, res) => {
    if (req.query.id) {
      const s = await db.collection("drivers").doc(String(req.query.id)).get();
      if (!s.exists) throw fail(404, "Chauffeur introuvable.");
      return res.json({ drivers: [card(s.id, s.data())] });
    }
    const raw = String(req.query.q || "").trim();
    if (raw.length < 2) throw fail(400, "Saisissez un nom, une plaque ou un numéro.");
    const found = new Map();
    const v = variants(raw);
    if (v.length) {
      for (const f of ["phoneNumber", "phone"]) {
        const q = await db.collection("drivers").where(f, "in", v).limit(5).get();
        q.docs.forEach((s) => found.set(s.id, s.data()));
      }
      if (!found.size) {
        try {
          const u = await admin.auth().getUserByPhoneNumber("+225" + raw.replace(/\D/g, "").slice(-10));
          const s = await db.collection("drivers").doc(u.uid).get();
          if (s.exists) found.set(s.id, s.data());
        } catch (_) {}
      }
    }
    if (!found.size) {
      const n = norm(raw);
      const all = await db.collection("drivers").limit(500).get();
      all.docs.forEach((s) => {
        const d = s.data();
        if (norm(nameOf(d)).includes(n) || norm(d.vehiclePlate).includes(n)) found.set(s.id, d);
      });
    }
    const drivers = [...found.entries()].slice(0, 15).map(([id, d]) => card(id, d));
    if (!drivers.length) throw fail(404, "Aucun chauffeur trouvé.");
    res.json({ drivers });
  }));

  app.post("/agent/recharge", auth, wrap(async (req, res) => {
    const { driverId, amount, ref, requestId, note } = req.body || {};
    const amt = Math.round(Number(amount));
    if (!driverId) throw fail(400, "Chauffeur manquant.");
    if (!Number.isFinite(amt) || amt < MIN || amt > MAX)
      throw fail(400, `Montant entre ${MIN} et ${MAX} F.`);
    if (!ref || String(ref).length < 8) throw fail(400, "Référence manquante.");
    const opRef = db.collection("agentRecharges")
      .doc((req.agent.uid + "_" + String(ref).slice(0, 64)).replace(/\//g, "_"));
    const dRef = db.collection("drivers").doc(String(driverId));
    const rqRef = requestId ? db.collection("agentRequests").doc(String(requestId)) : null;
    const out = await db.runTransaction(async (tx) => {
      const [op, d, rq] = await Promise.all([tx.get(opRef), tx.get(dRef), rqRef ? tx.get(rqRef) : null]);
      if (op.exists) {
        const o = op.data();
        return { amount: o.amount, balanceBefore: o.balanceBefore, balanceAfter: o.balanceAfter, duplicate: true };
      }
      if (!d.exists) throw fail(404, "Chauffeur introuvable.");
      const before = Number(d.data().walletBalance) || 0;
      const after = before + amt;
      tx.update(dRef, { walletBalance: after, lastWalletUpdate: FV.serverTimestamp() });
      tx.set(dRef.collection("walletTransactions").doc(), {
        type: "credit", amount: amt, source: "agent",
        description: "Recharge agent LUXORA (" + req.agent.name + ")",
        balanceAfter: after, agentId: req.agent.uid, agentName: req.agent.name,
        createdAt: FV.serverTimestamp() });
      tx.set(opRef, {
        agentId: req.agent.uid, agentName: req.agent.name, driverId: String(driverId),
        driverName: nameOf(d.data()), amount: amt, balanceBefore: before, balanceAfter: after,
        note: String(note || "").slice(0, 200), requestId: requestId || null,
        createdAt: FV.serverTimestamp() });
      if (rq && rq.exists && rq.data().status === "pending" && rq.data().driverId === String(driverId))
        tx.update(rqRef, { status: "done", doneBy: req.agent.uid, doneAt: FV.serverTimestamp() });
      return { amount: amt, balanceBefore: before, balanceAfter: after, duplicate: false };
    });
    res.json(out);
  }));

  app.get("/agent/requests", auth, wrap(async (_req, res) => {
    const q = await db.collection("agentRequests").where("status", "==", "pending").limit(50).get();
    const list = q.docs.map((s) => {
      const d = s.data();
      return { id: s.id, driverId: d.driverId, driverName: d.driverName || "", driverPhone: d.driverPhone || "",
        amount: d.amount || 0, at: d.createdAt ? d.createdAt.toMillis() : 0 };
    }).sort((a, b) => b.at - a.at);
    res.json({ requests: list });
  }));

  app.post("/agent/requests/:id/reject", auth, wrap(async (req, res) => {
    const ref = db.collection("agentRequests").doc(req.params.id);
    const s = await ref.get();
    if (!s.exists || s.data().status !== "pending") throw fail(404, "Demande introuvable.");
    await ref.update({ status: "rejected", doneBy: req.agent.uid, doneAt: FV.serverTimestamp() });
    res.json({ ok: true });
  }));

  app.get("/agent/history", auth, wrap(async (req, res) => {
    const q = await db.collection("agentRecharges").where("agentId", "==", req.agent.uid).limit(100).get();
    const list = q.docs.map((s) => {
      const d = s.data();
      return { driverName: d.driverName, amount: d.amount, balanceAfter: d.balanceAfter,
        at: d.createdAt ? d.createdAt.toMillis() : 0 };
    }).sort((a, b) => b.at - a.at);
    res.json({ history: list });
  }));
}
