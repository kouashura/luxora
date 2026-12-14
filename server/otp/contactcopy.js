// Copie le numéro du client dans la course une fois qu'un chauffeur l'a acceptée.
const ACTIVE = ["accepted", "driver_arriving", "arrived", "waiting", "in_progress"];

export default function mountContactCopy(app, { db }) {
  if (process.env.CONTACT_COPY_ENABLED === "0") return;
  const busy = new Set();

  async function fill(doc) {
    const b = doc.data();
    if (b.clientPhone || !b.clientId || busy.has(doc.id)) return;
    busy.add(doc.id);
    try {
      const u = await db.collection("users").doc(b.clientId).get();
      const d = u.exists ? u.data() : {};
      const phone = String(d.contactPhone || "").trim();
      if (!phone) return;
      const full = [d.firstName, d.lastName].filter(Boolean).join(" ");
      const name = String(full || d.displayName || b.clientName || "").trim() || "Client";
      await doc.ref.update({ clientPhone: phone, clientName: name });
    } catch (e) {
      console.error("contactcopy:", e.message);
    } finally {
      busy.delete(doc.id);
    }
  }

  db.collection("bookings").where("status", "in", ACTIVE).onSnapshot(
    (snap) => snap.docChanges().forEach((c) => {
      if (c.type !== "removed") fill(c.doc);
    }),
    (e) => console.error("contactcopy listener:", e.message),
  );
  console.log("contactcopy: actif");
}
