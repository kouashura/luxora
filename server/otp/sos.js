import crypto from "node:crypto";

export function mountSos(app, { admin, db, wa }) {
  const sent = new Map();
  const uidOf = async (req) => {
    const h = req.headers.authorization || "";
    try { return (await admin.auth().verifyIdToken(h.slice(7))).uid; } catch { return null; }
  };
  const route = (method, path, fn) => app[method](path, async (req, res) => {
    try {
      const uid = await uidOf(req);
      if (!uid) return res.status(401).json({ error: "session" });
      await fn(uid, req, res);
    } catch (e) {
      console.error(path, e.message);
      res.status(500).json({ error: "server" });
    }
  });
  const ref = (uid) => db.collection("trustedContacts").doc(uid);

  route("get", "/sos/contact", async (uid, _req, res) => res.json((await ref(uid).get()).data() || {}));

  route("post", "/sos/contact", async (uid, req, res) => {
    const name = String(req.body?.name || "").trim().slice(0, 40);
    let d = String(req.body?.phone || "").replace(/\D/g, "");
    if (d.length === 10) d = "225" + d;
    if (!name || d.length < 11 || d.length > 15) return res.status(400).json({ error: "invalid" });
    await ref(uid).set({ name, phone: "+" + d, updatedAt: Date.now() });
    res.json({ name, phone: "+" + d });
  });

  route("post", "/sos/alert", async (uid, _req, res) => {
    const c = (await ref(uid).get()).data();
    const recent = (sent.get(uid) || []).filter((t) => Date.now() - t < 3600000);
    const asClient = (await db.collection("bookings").where("clientId", "==", uid).get()).docs;
    const asDriver = (await db.collection("bookings").where("driverId", "==", uid).get()).docs;
    const docs = [...asClient, ...asDriver];
    const ride = docs.find((x) => x.data().driverId &&
      !["pending", "completed", "cancelled"].includes(x.data().status));
    let url = null, token = null;
    const b = ride?.data();
    if (ride) {
      token = b.shareToken;
      const old = token ? await db.collection("shares").doc(token).get() : null;
      if (!old?.exists || old.data().revoked) {
        token = crypto.randomBytes(18).toString("base64url");
        await db.collection("shares").doc(token).set({ bookingId: ride.id, clientId: b.clientId,
          createdAt: admin.firestore.FieldValue.serverTimestamp(), revoked: false });
        await ride.ref.update({ shareToken: token });
      }
      url = String(process.env.PUBLIC_BASE_URL || "").replace(/\/+$/, "") + "/t/" + token;
    }
    let ok = false;
    if (c && ride && wa.token && wa.phoneId && recent.length < 3) {
      const text = (t) => ({ type: "text", text: String(t).slice(0, 60) });
      const car = [b.driverVehicle, b.driverColor, b.driverPlate].filter(Boolean).join(" ") || "non précisé";
      const r = await fetch(`https://graph.facebook.com/${wa.version}/${wa.phoneId}/messages`, {
        method: "POST",
        signal: AbortSignal.timeout(10000),
        headers: { Authorization: `Bearer ${wa.token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ messaging_product: "whatsapp", to: c.phone.slice(1), type: "template",
          template: { name: "luxora_alerte", language: { code: wa.lang }, components: [
            { type: "body", parameters: [text((uid === b.driverId ? b.driverName : b.clientName) || "Votre proche"),
              text(new Date().toISOString().slice(11, 16)), text(car)] },
            { type: "button", sub_type: "url", index: "0", parameters: [text(token)] },
          ] } }),
      }).catch(() => null);
      ok = !!r?.ok;
      if (ok) sent.set(uid, [...recent, Date.now()]);
      else console.error("sos whatsapp", r?.status);
    }
    res.json({ sent: ok, url });
  });
}
