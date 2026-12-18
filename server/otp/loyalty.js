// loyalty.js : points de fidélité des clients et score d'excellence des chauffeurs.
// Toutes les valeurs du programme sont réunies dans CFG.
// Données : loyalty/{uid} (+ history) et driverScores/{driverId} (+ history), écrites par le serveur seul.
export const CFG = {
  client: {
    pointsPer: 100,        // 1 point pour 100 F payés (péages exclus)
    firstRide: 100,        // bonus première course
    ratingBonus: 5,        // avis donné dans les 24 h
    ratingWindowH: 24,
    tiers: [
      { id: "silver", min: 0, mult: 1 },
      { id: "gold", min: 2000, mult: 1.25 },
      { id: "black", min: 8000, mult: 1.5 },
    ],
    expiryDays: 365,
    voucherPoints: 500, voucherValue: 2500,
  },
  driver: {
    ride: 10, onTime: 3, onTimeSlackMin: 5,
    rating: { 5: 5, 4: 0, 3: -5, 2: -15, 1: -15 },
    cancelAfterAccept: -20, agentRelease: -30, ignored: -5, ignoredEvery: 3,
    windowDays: 30, ratingsKept: 50,
    levels: [
      { id: "platine", pts: 1200, rating: 4.85, commission: 0.12 },
      { id: "or", pts: 700, rating: 4.75, commission: 0.13 },
      { id: "argent", pts: 300, rating: 4.6, commission: 0.14 },
      { id: "bronze", pts: -Infinity, rating: 0, commission: 0.15 },
    ],
    warnBelow: 4.3, reviewBelow: 4.0, sanctionAfter: 20,
    bonus: { minRides: 60, amounts: [50000, 30000, 30000, 15000, 15000, 15000, 15000, 15000, 15000, 15000] },
  },
  nightlyHourUtc: Number(process.env.LOYALTY_HOUR_UTC || 2),
};

const C = CFG.client, D = CFG.driver;
const CLI = ["points", "earned", "tierPoints"];
const DRV = ["points30", "totalPoints"];
const DAY = 864e5;
const ms = (t) => (t && t.toMillis ? t.toMillis() : 0);
const monthKey = (d) => d.toISOString().slice(0, 7);

export function tierOf(p) {
  let t = C.tiers[0];
  for (const x of C.tiers) if (p >= x.min) t = x;
  return t;
}
export function levelOf(points30, avg, rated) {
  if (!rated) return D.levels[D.levels.length - 1];
  return D.levels.find((l) => points30 >= l.pts && avg >= l.rating) || D.levels[D.levels.length - 1];
}

let inst = null;
export function getLoyalty(admin, db) {
  if (!inst) inst = make(admin, db);
  return inst;
}

function make(admin, db) {
  const FV = admin.firestore.FieldValue, TS = admin.firestore.Timestamp;

  // Ligne d'historique écrite une seule fois (clé = motif_course) + mise à jour du solde.
  async function once(coll, owner, key, build, incFields) {
    const ref = db.collection(coll).doc(owner);
    const hRef = ref.collection("history").doc(key);
    return db.runTransaction(async (tx) => {
      const [h, s] = await Promise.all([tx.get(hRef), tx.get(ref)]);
      if (h.exists) return null;
      const r = build(s.exists ? s.data() : {});
      if (!r) return null;
      const pts = Math.round(r.pts || 0);
      const inc = {};
      if (pts) for (const f of incFields) if (!(f === "tierPoints" && pts < 0)) inc[f] = FV.increment(pts);
      tx.set(hRef, { pts, reason: r.reason, bookingId: r.bookingId || null, at: FV.serverTimestamp() });
      tx.set(ref, { ...(r.extra || {}), ...inc, updatedAt: FV.serverTimestamp() }, { merge: true });
      return pts;
    });
  }

  async function awardRide(id) {
    try {
      const b = (await db.collection("bookings").doc(id).get()).data();
      if (!b || b.status !== "completed") return;
      const amount = Math.max(0, (Number(b.finalPrice) || 0) - (Number(b.tollCost) || 0));
      if (b.clientId) {
        await once("loyalty", b.clientId, "ride_" + id, (cur) => {
          const tp = Number(cur.tierPoints) || 0;
          let pts = Math.floor((amount / C.pointsPer) * tierOf(tp).mult), reason = "course";
          if (!(Number(cur.rides) > 0)) { pts += C.firstRide; reason = "course + bienvenue"; }
          return { pts, reason, bookingId: id, extra: { rides: FV.increment(1), tier: tierOf(tp + pts).id } };
        }, CLI);
      }
      if (b.driverId) {
        await once("driverScores", b.driverId, "ride_" + id, () => {
          let pts = D.ride, reason = "course terminée";
          const acc = ms(b.acceptedAt), arr = ms(b.arrivedAt), eta = Number(b.offerEtaMin);
          if (acc && arr && eta > 0 && (arr - acc) / 60000 <= eta + D.onTimeSlackMin) {
            pts += D.onTime; reason += " + arrivée à l'heure";
          }
          return { pts, reason, bookingId: id,
            extra: { rides: FV.increment(1), ridesMonth: { [monthKey(new Date())]: FV.increment(1) } } };
        }, DRV);
      }
    } catch (e) { console.error("loyalty course", id, e.message); }
  }

  async function onRating(id) {
    try {
      const b = (await db.collection("bookings").doc(id).get()).data();
      if (!b || typeof b.rating !== "number" || b.status !== "completed") return;
      const r = Math.round(Math.max(1, Math.min(5, b.rating)));
      if (b.driverId) {
        await once("driverScores", b.driverId, "rating_" + id, (cur) => {
          const list = [...(Array.isArray(cur.recentRatings) ? cur.recentRatings : []), r].slice(-D.ratingsKept);
          const avg = Math.round((list.reduce((a, x) => a + x, 0) / list.length) * 100) / 100;
          return { pts: D.rating[r] ?? 0, reason: "note " + r + "/5", bookingId: id,
            extra: { recentRatings: list, ratingAvg: avg, ratedCount: FV.increment(1) } };
        }, DRV);
      }
      const rt = ms(b.ratedAt), done = ms(b.completedAt);
      if (b.clientId && rt && done && rt - done <= C.ratingWindowH * 3600000) {
        await once("loyalty", b.clientId, "rating_" + id,
          () => ({ pts: C.ratingBonus, reason: "avis donné", bookingId: id }), CLI);
      }
    } catch (e) { console.error("loyalty note", id, e.message); }
  }

  async function penalty(driverId, key, pts, reason, bookingId) {
    try {
      await once("driverScores", driverId, key, () => ({ pts, reason, bookingId }), DRV);
    } catch (e) { console.error("loyalty pénalité", key, e.message); }
  }

  // Offre laissée sans réponse : -5 toutes les 3.
  async function ignored(driverId) {
    try {
      const ref = db.collection("driverScores").doc(driverId);
      await db.runTransaction(async (tx) => {
        const cur = (await tx.get(ref)).data() || {};
        const streak = (Number(cur.ignoredStreak) || 0) + 1;
        if (streak < D.ignoredEvery) {
          tx.set(ref, { ignoredStreak: streak }, { merge: true });
          return;
        }
        tx.set(ref.collection("history").doc(), {
          pts: D.ignored, reason: D.ignoredEvery + " offres sans réponse", bookingId: null, at: FV.serverTimestamp(),
        });
        tx.set(ref, { ignoredStreak: 0, points30: FV.increment(D.ignored), totalPoints: FV.increment(D.ignored),
          updatedAt: FV.serverTimestamp() }, { merge: true });
      });
    } catch (e) { console.error("loyalty offre ignorée", e.message); }
  }

  const sumSince = async (ref, since, onlyPositive) => {
    const h = await ref.collection("history").where("at", ">", TS.fromMillis(since)).get();
    return h.docs.reduce((a, x) => {
      const p = Number(x.data().pts) || 0;
      return a + (onlyPositive && p < 0 ? 0 : p);
    }, 0);
  };

  // Calcul de nuit : niveaux chauffeurs, avertissements, niveaux clients, expiration, bonus mensuel.
  async function nightly(force) {
    const nowD = new Date(), today = nowD.toISOString().slice(0, 10);
    const mark = db.collection("config").doc("loyaltyJob");
    if (!force) {
      if (nowD.getUTCHours() < CFG.nightlyHourUtc) return null;
      const go = await db.runTransaction(async (tx) => {
        const m = (await tx.get(mark)).data() || {};
        if (m.lastRun === today) return false;
        tx.set(mark, { lastRun: today, startedAt: FV.serverTimestamp() }, { merge: true });
        return true;
      });
      if (!go) return null;
    }
    const now = Date.now();
    const prev = monthKey(new Date(Date.UTC(nowD.getUTCFullYear(), nowD.getUTCMonth() - 1, 1)));
    const report = { drivers: 0, clients: 0, bonus: null };

    const drivers = [];
    for (const doc of (await db.collection("driverScores").get()).docs) {
      const d = doc.data();
      const points30 = await sumSince(doc.ref, now - D.windowDays * DAY, false);
      const avg = Number(d.ratingAvg) || 0, n = Number(d.ratedCount) || 0;
      const lv = levelOf(points30, avg, n > 0);
      let warning = null;
      if (n >= D.sanctionAfter) warning = avg < D.reviewBelow ? "revue" : avg < D.warnBelow ? "avertissement" : null;
      await doc.ref.set({ points30, level: lv.id, commissionRate: lv.commission, warning,
        levelAt: FV.serverTimestamp() }, { merge: true });
      if (warning === "revue") {
        await db.collection("driverReviews").doc(doc.id).set({ ratingAvg: avg, ratedCount: n,
          status: "a_traiter", at: FV.serverTimestamp() }, { merge: true });
      }
      drivers.push({ driverId: doc.id, level: lv.id, points30, rating: avg,
        rides: Number((d.ridesMonth || {})[prev]) || 0 });
      report.drivers++;
    }

    for (const doc of (await db.collection("loyalty").get()).docs) {
      const d = doc.data();
      const earned12 = await sumSince(doc.ref, now - C.expiryDays * DAY, true);
      const bal = Number(d.points) || 0, points = Math.max(0, Math.min(bal, earned12));
      await doc.ref.set({ tierPoints: earned12, tier: tierOf(earned12).id, points,
        ...(points < bal ? { lastExpired: bal - points } : {}) }, { merge: true });
      report.clients++;
    }

    // Le 1er du mois : proposition de bonus top 10 Platine (à valider par l'équipe, rien n'est versé).
    if (nowD.getUTCDate() === 1) {
      const ref = db.collection("driverBonuses").doc(prev);
      if (!(await ref.get()).exists) {
        const top = drivers.filter((x) => x.level === "platine" && x.rides >= D.bonus.minRides)
          .sort((a, b) => b.points30 - a.points30 || b.rating - a.rating).slice(0, D.bonus.amounts.length)
          .map((x, i) => ({ ...x, rank: i + 1, amount: D.bonus.amounts[i] }));
        await ref.set({ month: prev, status: "a_valider", list: top,
          total: top.reduce((a, x) => a + x.amount, 0), createdAt: FV.serverTimestamp() });
        report.bonus = top.length;
      }
    }
    console.log("loyalty: calcul de nuit", JSON.stringify(report));
    return report;
  }

  return { awardRide, onRating, penalty, ignored, nightly };
}

export default function mountLoyalty(app, { admin, db }) {
  const L = getLoyalty(admin, db);
  const TS = admin.firestore.Timestamp;

  // Chauffeur qui annule après avoir accepté : -20.
  const since = Date.now() - 10 * 60000;
  db.collection("bookings").where("cancelledAt", ">", TS.fromMillis(since)).onSnapshot((s) => {
    for (const ch of s.docChanges()) {
      if (ch.type === "removed") continue;
      const b = ch.doc.data();
      if (b.status === "cancelled" && b.cancelledBy === "driver" && b.driverId && b.acceptedAt) {
        L.penalty(b.driverId, "cancel_" + ch.doc.id, D.cancelAfterAccept, "annulation après acceptation", ch.doc.id);
      }
    }
  }, (e) => console.error("loyalty annulations", e.message));

  setTimeout(() => L.nightly(false).catch((e) => console.error("loyalty nuit", e.message)), 60000);
  setInterval(() => L.nightly(false).catch((e) => console.error("loyalty nuit", e.message)), 15 * 60000);

  // Lancement manuel du calcul (agents uniquement), utile pour tester.
  app.post("/loyalty/nightly", async (req, res) => {
    try {
      const h = req.headers.authorization || "";
      if (!h.startsWith("Bearer ")) return res.status(401).json({ error: "not_signed_in" });
      const uid = (await admin.auth().verifyIdToken(h.slice(7))).uid;
      const a = await db.collection("agents").doc(uid).get();
      if (!a.exists || a.data().active !== true) return res.status(403).json({ error: "forbidden" });
      res.json(await L.nightly(true));
    } catch (e) {
      console.error("loyalty/nightly", e.message);
      res.status(500).json({ error: "server_error" });
    }
  });
  // Chauffeurs favoris du client : infos publiques (les fiches chauffeurs sont privées).
  // Seulement les chauffeurs avec qui le client a déjà terminé une course.
  const ACTIVE = ["accepted", "driver_arriving", "arrived", "waiting", "in_progress"];
  app.get("/favorites/drivers", async (req, res) => {
    try {
      const h = req.headers.authorization || "";
      if (!h.startsWith("Bearer ")) return res.status(401).json({ error: "not_signed_in" });
      let uid;
      try { uid = (await admin.auth().verifyIdToken(h.slice(7))).uid; }
      catch (_) { return res.status(401).json({ error: "session_expired" }); }
      const favs = await db.collection("users").doc(uid).collection("favorite_drivers").limit(20).get();
      const out = [];
      for (const f of favs.docs) {
        const id = String(f.data().driverId || f.id);
        if (!/^[A-Za-z0-9]{10,40}$/.test(id)) continue;
        const rode = await db.collection("bookings").where("clientId", "==", uid)
          .where("driverId", "==", id).where("status", "==", "completed").limit(1).get();
        if (rode.empty) continue;
        const [ds, ss, act] = await Promise.all([
          db.collection("drivers").doc(id).get(),
          db.collection("driverScores").doc(id).get(),
          db.collection("bookings").where("driverId", "==", id).where("status", "in", ACTIVE).limit(1).get(),
        ]);
        if (!ds.exists || ds.data().deleted === true) continue;
        const d = ds.data(), s = ss.exists ? ss.data() : {};
        const full = String(d.fullName || "").trim().split(/\s+/);
        const first = String(d.firstName || full[0] || "Chauffeur");
        const last = String(d.lastName || full.slice(1).join(" ") || "");
        const since = ms(d.kycReviewedAt) || ms(d.createdAt);
        out.push({
          id, firstName: first, lastName: last ? last[0].toUpperCase() + "." : "",
          rating: Number(s.ratingAvg) || Number(d.rating) || 5,
          rides: Number(s.rides) || Number(d.tripCount) || 0,
          years: since ? Math.floor((Date.now() - since) / (365 * DAY)) : 0,
          vehicle: [d.vehicleBrand, d.vehicleModel].filter(Boolean).join(" "),
          status: d.isOnline !== true ? "offDuty" : act.empty ? "available" : "onRide",
          level: s.level || "bronze",
        });
      }
      res.json({ drivers: out });
    } catch (e) {
      console.error("favorites/drivers", e.message);
      res.status(500).json({ error: "server_error" });
    }
  });
  console.log("loyalty: actif");
}
