// rideGuard.js : un chauffeur hors ligne ne peut avoir AUCUNE course active ou réservée.
// Filet de sécurité côté serveur : couvre une app fermée, une ancienne version, ou un passage
// hors ligne fait depuis la console Firebase.
const OPEN = ["accepted", "driver_arriving", "arrived", "waiting", "in_progress", "queued"];
const GRACE_MS = Number(process.env.OFFLINE_GRACE_SEC || 90) * 1000; // évite les courses d'acceptation en cours
const EVERY_MS = Number(process.env.OFFLINE_GUARD_EVERY_SEC || 45) * 1000;
const ms = (t) => (t && t.toMillis ? t.toMillis() : 0);

export function mountRideGuard(app, { admin, db }) {
  if (process.env.OFFLINE_GUARD === "0") {
    console.log("rideGuard: désactivé");
    return { sweep: async () => 0 };
  }
  const FV = admin.firestore.FieldValue;
  let running = false;

  async function cancelOne(bookingRef, driverRef) {
    return db.runTransaction(async (tx) => {
      const [b, d] = await Promise.all([tx.get(bookingRef), tx.get(driverRef)]);
      const st = b.exists ? b.data().status : null;
      if (!OPEN.includes(st)) return false; // déjà terminée ou annulée
      if (!d.exists || d.data().isOnline !== false) return false; // le chauffeur est revenu en ligne
      tx.update(bookingRef, {
        status: "cancelled",
        cancelledBy: "system",
        cancelReason: "driver_offline",
        cancelledAt: FV.serverTimestamp(),
        updatedAt: FV.serverTimestamp(),
      });
      return true;
    });
  }

  async function sweep() {
    if (running) return 0;
    running = true;
    let n = 0;
    try {
      const snap = await db.collection("bookings").where("status", "in", OPEN).limit(300).get();
      if (snap.empty) return 0;
      const now = Date.now();
      const rows = [];
      for (const doc of snap.docs) {
        const b = doc.data();
        if (!b.driverId) continue;
        const since = Math.max(ms(b.acceptedAt), ms(b.queuedAt), ms(b.updatedAt));
        if (since && now - since < GRACE_MS) continue;
        rows.push({ ref: doc.ref, id: doc.id, driverId: String(b.driverId), status: b.status });
      }
      if (!rows.length) return 0;
      const ids = [...new Set(rows.map((r) => r.driverId))];
      const drivers = await db.getAll(...ids.map((id) => db.collection("drivers").doc(id)));
      const offline = new Set(
        drivers.filter((x) => x.exists && x.data().isOnline === false).map((x) => x.id)
      );
      for (const r of rows) {
        if (!offline.has(r.driverId)) continue;
        try {
          if (await cancelOne(r.ref, db.collection("drivers").doc(r.driverId))) {
            n++;
            console.log("rideGuard: course annulée (chauffeur hors ligne)", r.id, r.status, r.driverId.slice(0, 6));
          }
        } catch (e) {
          console.error("rideGuard: annulation impossible", r.id, e.message);
        }
      }
    } catch (e) {
      console.error("rideGuard sweep", e.message);
    } finally {
      running = false;
    }
    return n;
  }

  setTimeout(() => sweep(), 20000);
  setInterval(() => sweep(), EVERY_MS);
  console.log("rideGuard: actif (délai de grâce", GRACE_MS / 1000, "s)");
  return { sweep };
}
export default mountRideGuard;
