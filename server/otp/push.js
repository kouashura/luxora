// Notifications push : nouveaux messages de chat + nouvelles offres de course.
// Coupures : PUSH_ENABLED=0 (tout), CHAT_PUSH_ENABLED=0, OFFER_PUSH_ENABLED=0
const ACTIVE = ["accepted", "driver_arriving", "arrived", "waiting", "in_progress"];
const CHANNEL = "luxora_high_importance";

export default function mountPush(app, { admin, db }) {
  if (process.env.PUSH_ENABLED === "0") return;

  async function tokenOf(coll, uid) {
    if (!uid) return null;
    const s = await db.collection(coll).doc(uid).get();
    if (!s.exists) return null;
    const d = s.data();
    if (d.notifPush === false) { console.log("push: désactivées par", coll, String(uid).slice(0, 6)); return null; }
    return d.fcmToken || null;
  }

  async function push(coll, uid, title, body, data) {
    try {
      const token = await tokenOf(coll, uid);
      if (!token) { console.log("push: pas de jeton pour", coll, String(uid).slice(0, 6)); return; }
      await admin.messaging().send({
        token,
        notification: { title: String(title).slice(0, 60), body: String(body).slice(0, 140) },
        data: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, String(v)])),
        android: { priority: "high", notification: { channelId: CHANNEL, sound: "default" } },
      });
      console.log("push: envoyé", coll, String(uid).slice(0, 6), "|", title);
    } catch (e) {
      console.error("push: échec", String(uid).slice(0, 6), e.code || e.message);
      if (/not-registered|invalid-registration/.test(String(e.code))) {
        await db.collection(coll).doc(uid)
          .update({ fcmToken: admin.firestore.FieldValue.delete() }).catch(() => {});
      }
    }
  }

  // ─── Chat : on écoute les messages des courses actives ───
  if (process.env.CHAT_PUSH_ENABLED !== "0") {
    const books = new Map();
    db.collection("bookings").where("status", "in", ACTIVE).onSnapshot(
      (snap) => snap.docChanges().forEach((c) => {
        const id = c.doc.id;
        if (c.type === "removed") {
          const e = books.get(id);
          if (e) { e.unsub(); books.delete(id); }
          return;
        }
        const known = books.get(id);
        if (known) { known.b = c.doc.data(); return; }
        const e = { b: c.doc.data(), unsub: () => {} };
        books.set(id, e);
        let first = true; // le premier envoi = messages déjà existants
        e.unsub = db.collection("bookings").doc(id).collection("messages").onSnapshot(
          (ms) => {
            if (first) { first = false; return; }
            ms.docChanges().forEach((m) => {
              if (m.type !== "added") return;
              const msg = m.doc.data(), b = e.b;
              if (msg.role === "client") {
                push("drivers", b.driverId, b.clientName || "Client", msg.text || "", { type: "chat", bookingId: id });
              } else if (msg.role === "driver") {
                push("users", b.clientId, b.driverName || "Votre chauffeur", msg.text || "", { type: "chat", bookingId: id });
              }
            });
          },
          (err) => console.error("push chat:", err.message),
        );
      }),
      (err) => console.error("push bookings:", err.message),
    );
  }

  // ─── Offres : le chauffeur est alerté même écran éteint ───
  if (process.env.OFFER_PUSH_ENABLED !== "0") {
    const seen = new Map();
    let ready = false;
    db.collection("bookings").where("status", "==", "pending").onSnapshot(
      (snap) => {
        snap.docChanges().forEach((c) => {
          if (c.type === "removed") { seen.delete(c.doc.id); return; }
          const b = c.doc.data();
          const now = new Set(b.offered || []);
          const prev = seen.get(c.doc.id) || new Set();
          seen.set(c.doc.id, now);
          if (!ready) return;
          const from = b.pickupAddress || b.pickup || "Départ";
          const to = b.destinationAddress || b.destination || "";
          for (const uid of now) {
            if (!prev.has(uid)) {
              push("drivers", uid, "Nouvelle course", to ? `${from} → ${to}` : from, { type: "offer", bookingId: c.doc.id });
            }
          }
        });
        ready = true;
      },
      (err) => console.error("push offres:", err.message),
    );
  }
  console.log("push: actif");
}
