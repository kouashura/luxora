import * as dp from "./digitalpaye.js";

let DB, FV;
const wrap = (fn) => (req, res) => fn(req, res).catch((e) => {
  console.error("ridepay", e.message);
  res.status(500).json({ error: "server" });
});

// Relit le statut chez DigitalPaye ; si payé : course payée + chauffeur crédité.
export async function settleRidePayment(id) {
  const ref = DB.collection("ridePayments").doc(id);
  const snap = await ref.get();
  if (!snap.exists) return "not_found";
  const p = snap.data();
  if (["paid", "duplicate"].includes(p.status)) return p.status;
  if (!p.providerRef) return p.status;
  const r = await dp.retrieve(p.providerRef);
  if (r.state === "failed") { await ref.update({ status: "failed" }); return "failed"; }
  if (r.state !== "paid") return "pending";
  if (r.amount != null && r.amount < p.amount) {
    await ref.update({ status: "underpaid", charged: r.amount });
    return "underpaid";
  }
  return DB.runTransaction(async (tx) => {
    const bRef = DB.collection("bookings").doc(p.bookingId);
    const dRef = DB.collection("drivers").doc(p.driverId);
    const [ps, bs, ds] = [await tx.get(ref), await tx.get(bRef), await tx.get(dRef)];
    if (["paid", "duplicate"].includes(ps.data().status)) return ps.data().status;
    if (bs.data()?.paid === true) {
      tx.update(ref, { status: "duplicate", settledAt: FV.serverTimestamp() });
      return "duplicate";
    }
    const bal = Number(ds.data()?.walletBalance) || 0;
    tx.update(ref, { status: "paid", paidAt: FV.serverTimestamp() });
    tx.update(bRef, { paid: true, paidAt: FV.serverTimestamp(), paymentMethod: "wave", paymentId: id });
    tx.update(dRef, { walletBalance: bal + p.amount, lastWalletUpdate: FV.serverTimestamp() });
    tx.set(dRef.collection("walletTransactions").doc(), {
      type: "credit", amount: p.amount, source: "ride_wave",
      bookingId: p.bookingId, createdAt: FV.serverTimestamp(),
    });
    return "paid";
  });
}

export default function mountRidePay(app, { admin, db }) {
  DB = db; FV = admin.firestore.FieldValue;
  const uidOf = async (req) => {
    const h = req.headers.authorization || "";
    try { return (await admin.auth().verifyIdToken(h.slice(7))).uid; } catch { return null; }
  };
  const wave = Object.entries(dp.OPERATORS).find(([, o]) => /^WAVE/.test(String(o.code)));

  app.post("/rides/pay", wrap(async (req, res) => {
    const uid = await uidOf(req);
    if (!uid) return res.status(401).json({ error: "session" });
    if (!wave) return res.status(503).json({ error: "wave_unavailable" });
    const { bookingId, phone } = req.body || {};
    const bSnap = await DB.collection("bookings").doc(String(bookingId || "x")).get();
    if (!bSnap.exists || bSnap.data().clientId !== uid) return res.status(404).json({ error: "not_found" });
    const b = bSnap.data();
    if (b.status !== "completed" || !b.finalPrice || !b.driverId) return res.status(409).json({ error: "not_payable" });
    if (b.paid === true) return res.status(409).json({ error: "already_paid" });
    const ph = String(phone || "").replace(/\D/g, "").slice(-10);
    if (!/^\d{10}$/.test(ph)) return res.status(400).json({ error: "invalid_phone" });
    const amount = Math.round(Number(b.finalPrice));
    const ref = DB.collection("ridePayments").doc();
    await ref.set({ bookingId: bSnap.id, clientId: uid, driverId: b.driverId, amount,
      operator: wave[0], status: "pending", createdAt: FV.serverTimestamp() });
    try {
      const c = await dp.collect({
        amount, currency: "XOF", operator_code: wave[1].code, country: "CI",
        external_ref: "ride_" + ref.id,
        payer: { phone: ph, first_name: b.clientName || "Client", last_name: "Luxora" },
        note: "Course Luxora",
        metadata: { uid, purpose: "ride_payment", bookingId: bSnap.id },
      });
      await ref.update({ providerRef: c.reference });
      res.json({ id: ref.id, status: "pending", url: c.url || null });
    } catch (e) {
      console.error("ride collect failed:", e.status || "", e.message);
      await ref.update({ status: "failed" });
      res.status(502).json({ error: "provider_error" });
    }
  }));

  app.post("/rides/pay/:id/check", wrap(async (req, res) => {
    const uid = await uidOf(req);
    if (!uid) return res.status(401).json({ error: "session" });
    const s = await DB.collection("ridePayments").doc(req.params.id).get();
    if (!s.exists || s.data().clientId !== uid) return res.status(404).json({ error: "not_found" });
    res.json({ status: await settleRidePayment(req.params.id) });
  }));
}
