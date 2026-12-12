// Distribution des courses par le serveur + file d'attente (course suivante).
// Désactivé tant que DISPATCH_ENABLED !== "true" : l'ancien fonctionnement continue.
const env = process.env;
const ENABLED = env.DISPATCH_ENABLED === "true";
const OFFER_SEC = Number(env.OFFER_SECONDS || 20);
const DEFAULT_MIN_BAL = Number(env.DEFAULT_MIN_BALANCE || 0); // = kDefaultMinBalance de l'app
const NO_DRIVER_MIN = Number(env.NO_DRIVER_MINUTES || 10);
const TICK_MS = 5000;
const FRESH_MS = 90000;
const SPEED = 25; // km/h en ville
const RADII = [3, 5, 8, 30];
const QUEUE = { remainKm: 1.5, remainMin: 4, pickupKm: 2.5, maxMin: 25, extraMin: 2, farKm: 6 };
const W = { prox: 0.5, rating: 0.2, reliab: 0.15, regular: 0.1, fair: 0.05 };
const PREMIUM = ["limousine", "prestige"];
const PREMIUM_MIN = { rating: 4.3, count: 20 };
const ACTIVE = ["accepted", "driver_arriving", "arrived", "waiting", "in_progress"];
const CLASSES = ["berline", "suv", "van", "limousine", "prestige"];
const DRIVER_FIELDS = ["driverName", "driverPhone", "driverVehicle", "driverPlate",
  "driverBrand", "driverColor", "driverRating", "driverLocation", "driverLocationUpdatedAt"];

const classOf = (id) => {
  const s = String(id || "").toLowerCase();
  return CLASSES.find((k) => s.includes(k)) || "berline";
};
const ms = (t) => (t && typeof t.toMillis === "function" ? t.toMillis() : null);
const ll = (v) => {
  if (!v) return null;
  const lat = v.latitude ?? v.lat, lng = v.longitude ?? v.lng ?? v.lon;
  return typeof lat === "number" && typeof lng === "number" ? { lat, lng } : null;
};
function haversine(a, b) {
  const R = 6371000, rad = Math.PI / 180;
  const dLat = (b.lat - a.lat) * rad, dLng = (b.lng - a.lng) * rad;
  const x = Math.sin(dLat / 2) ** 2 +
    Math.cos(a.lat * rad) * Math.cos(b.lat * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(x));
}
const roadKm = (a, b) => (haversine(a, b) * 1.3) / 1000;
const minutes = (km) => (km / SPEED) * 60;
const clamp = (v, a, b) => Math.min(Math.max(v, a), b);
const today = () => new Date().toISOString().slice(0, 10);

function avgRating(d) {
  const n = Number(d.ratingCount) || 0;
  return { n, avg: n > 0 ? (Number(d.ratingSum) || 0) / n : 4.5 };
}

function score(d, distKm, radiusKm, now, queue) {
  const { n, avg } = avgRating(d);
  const bay = (avg * n + 4.5 * 10) / (n + 10);
  const made = Number(d.offersMade) || 0, acc = Number(d.offersAccepted) || 0;
  const since = Math.max(ms(d.lastRideAt) || 0, ms(d.onlineAt) || 0);
  const prox = clamp(1 - distKm / radiusKm, 0, 1);
  const rating = clamp((bay - 3) / 2, 0, 1);
  const reliab = clamp((acc + 4) / (made + 5), 0, 1);
  const regular = clamp((d.activeDays || []).length / 14, 0, 1);
  const fair = queue || !since ? 0 : clamp((now - since) / 3600000, 0, 1);
  return W.prox * prox + W.rating * rating + W.reliab * reliab +
    W.regular * regular + W.fair * fair;
}

function eligible(d, cls, now) {
  if (d.kycStatus !== "approved") return false;
  if (String(d.phoneNumber || "").length < 10 || String(d.vehiclePlate || "").length < 4) return false;
  const min = d.walletMinBalance != null ? Number(d.walletMinBalance) : DEFAULT_MIN_BAL;
  if ((Number(d.walletBalance) || 0) < min) return false;
  const seen = Math.max(ms(d.locationUpdatedAt) || 0, ms(d.presenceAt) || 0);
  if (!seen || now - seen > FRESH_MS || !ll(d.location)) return false;
  if (d.vehicleClass && classOf(d.vehicleClass) !== cls) return false;
  if (PREMIUM.includes(cls)) {
    const { n, avg } = avgRating(d);
    if (n >= PREMIUM_MIN.count && avg < PREMIUM_MIN.rating) return false;
  }
  return true;
}

export default function mountDispatch(app, { admin, db }) {
  const FV = admin.firestore.FieldValue;
  const TS = admin.firestore.Timestamp;
  const fail = (code, msg) => Object.assign(new Error(msg), { httpCode: code });
  const bookings = db.collection("bookings");

  async function authUid(req) {
    const h = req.headers.authorization || "";
    if (!h.startsWith("Bearer ")) throw fail(401, "not_signed_in");
    try { return (await admin.auth().verifyIdToken(h.slice(7))).uid; }
    catch (_) { throw fail(401, "session_expired"); }
  }
  const bookingId = (req) => {
    const id = String((req.body || {}).bookingId || "");
    if (!id || id.includes("/")) throw fail(400, "bad_booking");
    return id;
  };
  const wrap = (name, fn) => async (req, res) => {
    try { res.json(await fn(req)); }
    catch (e) {
      const code = e.httpCode || 500;
      if (code === 500) console.error(name + ":", e);
      res.status(code).json({ error: code === 500 ? "server_error" : e.message });
    }
  };

  // ── Libération d'une course (retour en pending) ──
  function releaseWrites(tx, ref, uid) {
    const del = {};
    for (const f of DRIVER_FIELDS) del[f] = FV.delete();
    tx.update(ref, {
      ...del, status: "pending", driverId: FV.delete(), queuedAt: FV.delete(),
      queueAfter: FV.delete(), queueEtaMin: FV.delete(), offeredTo: FV.delete(),
      offerExpiresAt: FV.delete(), offerKind: FV.delete(), offerEtaMin: FV.delete(),
      declinedBy: FV.arrayUnion(uid), triedBy: FV.arrayUnion(uid),
      offerAttempts: 0, releasedAt: FV.serverTimestamp(), updatedAt: FV.serverTimestamp(),
    });
  }
  async function releaseQueued(ref, uid) {
    await db.runTransaction(async (tx) => {
      const s = await tx.get(ref), b = s.data();
      if (!b || b.status !== "queued" || b.driverId !== uid) return;
      releaseWrites(tx, ref, uid);
    });
  }
  async function activateQueued(ref, uid) {
    return db.runTransaction(async (tx) => {
      const s = await tx.get(ref), b = s.data();
      if (!b || b.status !== "queued" || b.driverId !== uid) return "skip";
      const act = await tx.get(bookings.where("driverId", "==", uid).where("status", "in", ACTIVE).limit(1));
      if (!act.empty) return "skip";
      const d = (await tx.get(db.collection("drivers").doc(uid))).data() || {};
      const loc = ll(d.location), pu = ll(b.pickupLocation);
      if (loc && pu && roadKm(loc, pu) > QUEUE.farKm) { releaseWrites(tx, ref, uid); return "released"; }
      tx.update(ref, {
        status: "accepted", acceptedAt: FV.serverTimestamp(), // remet à zéro l'annulation gratuite
        queuedActivatedAt: FV.serverTimestamp(), queuedAt: FV.delete(),
        queueAfter: FV.delete(), queueEtaMin: FV.delete(),
        ...(loc ? { driverLocation: d.location, driverLocationUpdatedAt: FV.serverTimestamp() } : {}),
        updatedAt: FV.serverTimestamp(),
      });
      return "accepted";
    });
  }

  // ── Statistiques écrites par le serveur (courses terminées, notes) ──
  let sinceDone = Date.now() - 3 * 86400000, sinceRate = sinceDone;
  async function countTrip(ref) {
    await db.runTransaction(async (tx) => {
      const b = (await tx.get(ref)).data();
      if (!b || b.tripCounted || !b.driverId || b.status !== "completed") return;
      const dRef = db.collection("drivers").doc(b.driverId);
      if (!(await tx.get(dRef)).exists) return;
      tx.update(ref, { tripCounted: true });
      tx.update(dRef, { tripCount: FV.increment(1), lastRideAt: b.completedAt || FV.serverTimestamp() });
    });
  }
  async function countRating(ref) {
    await db.runTransaction(async (tx) => {
      const b = (await tx.get(ref)).data();
      if (!b || b.ratingCounted || !b.driverId) return;
      const r = Number(b.rating);
      if (!Number.isInteger(r) || r < 1 || r > 5) return;
      const dRef = db.collection("drivers").doc(b.driverId);
      const d = (await tx.get(dRef)).data();
      if (!d) return;
      const sum = (Number(d.ratingSum) || 0) + r, n = (Number(d.ratingCount) || 0) + 1;
      tx.update(ref, { ratingCounted: true });
      tx.update(dRef, { ratingSum: sum, ratingCount: n, rating: Math.round((sum / n) * 100) / 100 });
    });
  }
  async function syncStats() {
    const done = await bookings.where("completedAt", ">", TS.fromMillis(sinceDone))
      .orderBy("completedAt").limit(50).get();
    for (const doc of done.docs) {
      const t = ms(doc.data().completedAt);
      if (t) sinceDone = Math.max(sinceDone, t - 1);
      await countTrip(doc.ref);
    }
    const rated = await bookings.where("ratedAt", ">", TS.fromMillis(sinceRate))
      .orderBy("ratedAt").limit(50).get();
    for (const doc of rated.docs) {
      const t = ms(doc.data().ratedAt);
      if (t) sinceRate = Math.max(sinceRate, t - 1);
      await countRating(doc.ref);
    }
  }

  // ── Choix du chauffeur ──
  function choose(b, pickup, cls, radius, tried, ctx, now) {
    const free = [], queue = [];
    for (const { uid, d } of ctx.drivers) {
      if (tried.has(uid) || ctx.offered.has(uid) || !eligible(d, cls, now)) continue;
      const loc = ll(d.location);
      const cur = ctx.active.get(uid);
      if (!cur) {
        const km = roadKm(loc, pickup);
        if (km <= radius) free.push({ uid, kind: "free", etaMin: minutes(km), s: score(d, km, radius, now, false) });
      } else if (cur.status === "in_progress" && !ctx.queued.has(uid)) {
        const dest = ll(cur.destinationLocation);
        if (!dest) continue;
        const remKm = roadKm(loc, dest), remMin = minutes(remKm);
        if (!(remKm <= QUEUE.remainKm || remMin <= QUEUE.remainMin)) continue;
        const pkKm = roadKm(dest, pickup);
        if (pkKm > QUEUE.pickupKm) continue;
        const eta = remMin + minutes(pkKm);
        queue.push({ uid, kind: "queue", etaMin: eta, s: score(d, (eta * SPEED) / 60, radius, now, true) });
      }
    }
    const bestFree = free.length ? Math.min(...free.map((c) => c.etaMin)) : null;
    const okQueue = queue.filter((c) => bestFree == null || c.etaMin <= bestFree + QUEUE.extraMin);
    const all = [...free, ...okQueue].sort((x, y) => y.s - x.s);
    return all[0] || null;
  }

  async function offer(ref, pick) {
    const now = Date.now();
    return db.runTransaction(async (tx) => {
      const b = (await tx.get(ref)).data();
      if (!b || b.status !== "pending") return false;
      if (b.offeredTo && (ms(b.offerExpiresAt) || 0) > now) return false;
      const dRef = db.collection("drivers").doc(pick.uid);
      if (!(await tx.get(dRef)).exists) return false;
      tx.update(ref, {
        offeredTo: pick.uid, offerKind: pick.kind, offerEtaMin: Math.round(pick.etaMin),
        offerExpiresAt: TS.fromMillis(now + OFFER_SEC * 1000), offeredAt: FV.serverTimestamp(),
        offerAttempts: FV.increment(1), triedBy: FV.arrayUnion(pick.uid),
      });
      tx.update(dRef, { offersMade: FV.increment(1) });
      return true;
    });
  }

  async function dispatchOne(doc, ctx, now) {
    const b = doc.data();
    if (b.offeredTo && (ms(b.offerExpiresAt) || 0) > now) return;
    const start = ms(b.releasedAt) || ms(b.createdAt) || now;
    const age = now - (ms(b.createdAt) || now);
    if (age > NO_DRIVER_MIN * 60000) {
      await doc.ref.update({ status: "cancelled", cancelledBy: "system",
        cancelReason: "no_driver_available", updatedAt: FV.serverTimestamp() });
      return;
    }
    const pickup = ll(b.pickupLocation);
    if (!pickup) return;
    const attempts = Number(b.offerAttempts) || 0, since = now - start;
    const first = attempts >= 8 || since > 180000 ? 2 : attempts >= 5 || since > 90000 ? 1 : 0;
    const cls = classOf(b.vehicleId);
    const tried = new Set([...(b.triedBy || []), ...(b.declinedBy || [])]);
    let pick = null;
    for (let i = first; i < RADII.length && !pick; i++) pick = choose(b, pickup, cls, RADII[i], tried, ctx, now);
    if (!pick) {
      // Tous essayés : nouveau tour (les refus explicites restent exclus).
      if ((b.triedBy || []).length) await doc.ref.update({ triedBy: [] });
      return;
    }
    if (await offer(doc.ref, pick)) ctx.offered.add(pick.uid);
  }

  let running = false;
  async function tick() {
    if (!ENABLED || running) return;
    running = true;
    try {
      const now = Date.now();
      await syncStats();
      const [pend, act, que, drv] = await Promise.all([
        bookings.where("status", "==", "pending").limit(50).get(),
        bookings.where("status", "in", ACTIVE).get(),
        bookings.where("status", "==", "queued").get(),
        db.collection("drivers").where("isOnline", "==", true).get(),
      ]);
      const active = new Map(), queued = new Map(), offered = new Set();
      act.docs.forEach((x) => { const v = x.data(); if (v.driverId) active.set(v.driverId, { id: x.id, ...v }); });
      que.docs.forEach((x) => queued.set(x.data().driverId, x.id));
      pend.docs.forEach((x) => {
        const v = x.data();
        if (v.offeredTo && (ms(v.offerExpiresAt) || 0) > now) offered.add(v.offeredTo);
      });

      for (const x of que.docs) {
        const b = x.data(), uid = b.driverId;
        if (!active.has(uid)) {
          const r = await activateQueued(x.ref, uid);
          if (r === "accepted") active.set(uid, { id: x.id, status: "accepted" });
          if (r !== "skip") queued.delete(uid);
        } else if (now - (ms(b.queuedAt) || now) > QUEUE.maxMin * 60000) {
          await releaseQueued(x.ref, uid);
          queued.delete(uid);
        }
      }

      const drivers = [];
      for (const x of drv.docs) {
        const d = x.data();
        drivers.push({ uid: x.id, d });
        const seen = Math.max(ms(d.locationUpdatedAt) || 0, ms(d.presenceAt) || 0);
        const days = d.activeDays || [];
        if (seen && now - seen <= FRESH_MS && days[days.length - 1] !== today()) {
          await x.ref.update({ activeDays: [...days.slice(-13), today()] }).catch(() => {});
        }
      }
      const ctx = { drivers, active, queued, offered };
      for (const x of pend.docs) await dispatchOne(x, ctx, now);
    } catch (e) {
      console.error("dispatch tick:", e);
    } finally {
      running = false;
    }
  }
  const kick = () => { if (ENABLED) setTimeout(tick, 200); };

  // Dès qu'une course se termine, on active la suivante sans attendre le prochain cycle.
  app.use("/rides/complete", (req, res, next) => {
    res.on("finish", () => { if (res.statusCode === 200) kick(); });
    next();
  });

  app.post("/rides/accept", wrap("rides/accept", async (req) => {
    const uid = await authUid(req), id = bookingId(req);
    const ref = bookings.doc(id), dRef = db.collection("drivers").doc(uid);
    return db.runTransaction(async (tx) => {
      const b = (await tx.get(ref)).data();
      if (!b) throw fail(404, "not_found");
      if (b.status !== "pending") throw fail(409, "not_available");
      if (b.offeredTo !== uid) throw fail(403, "not_offered_to_you");
      if ((ms(b.offerExpiresAt) || 0) + 3000 < Date.now()) throw fail(409, "offer_expired");
      const d = (await tx.get(dRef)).data();
      if (!d) throw fail(404, "driver_not_found");
      if (!d.isOnline || d.kycStatus !== "approved") throw fail(403, "not_available_driver");
      if (String(d.phoneNumber || "").length < 10 || String(d.vehiclePlate || "").length < 4) {
        throw fail(403, "profile_incomplete");
      }
      const min = d.walletMinBalance != null ? Number(d.walletMinBalance) : DEFAULT_MIN_BAL;
      if ((Number(d.walletBalance) || 0) < min) throw fail(402, "low_balance");
      const act = await tx.get(bookings.where("driverId", "==", uid).where("status", "in", ACTIVE));
      const que = await tx.get(bookings.where("driverId", "==", uid).where("status", "==", "queued").limit(1));
      const kind = b.offerKind === "queue" ? "queue" : "free";
      let after = null;
      if (kind === "queue") {
        after = act.docs.find((x) => x.data().status === "in_progress");
        if (!after || !que.empty) throw fail(409, "queue_not_possible");
      } else if (!act.empty) throw fail(409, "already_in_ride");

      let name = `${d.firstName || ""} ${d.lastName || ""}`.trim();
      if (!name) name = String(d.fullName || "").trim();
      const info = {
        ...(name ? { driverName: name } : {}),
        ...(d.phoneNumber ? { driverPhone: d.phoneNumber } : {}),
        ...(d.vehicleModel ? { driverVehicle: d.vehicleModel } : {}),
        ...(d.vehiclePlate ? { driverPlate: d.vehiclePlate } : {}),
        ...(d.vehicleBrand ? { driverBrand: d.vehicleBrand } : {}),
        ...(d.vehicleColor ? { driverColor: d.vehicleColor } : {}),
        ...(typeof d.rating === "number" ? { driverRating: d.rating } : {}),
      };
      const clear = { offeredTo: FV.delete(), offerExpiresAt: FV.delete(), offerKind: FV.delete(), offerEtaMin: FV.delete() };
      if (kind === "queue") {
        tx.update(ref, { ...info, ...clear, driverId: uid, status: "queued",
          queuedAt: FV.serverTimestamp(), queueAfter: after.id,
          queueEtaMin: Number(b.offerEtaMin) || 0, updatedAt: FV.serverTimestamp() });
      } else {
        tx.update(ref, { ...info, ...clear, driverId: uid, status: "accepted",
          acceptedAt: FV.serverTimestamp(),
          ...(d.location ? { driverLocation: d.location, driverLocationUpdatedAt: FV.serverTimestamp() } : {}),
          updatedAt: FV.serverTimestamp() });
      }
      tx.update(dRef, { offersAccepted: FV.increment(1) });
      return { ok: true, status: kind === "queue" ? "queued" : "accepted" };
    });
  }));

  app.post("/rides/decline", wrap("rides/decline", async (req) => {
    const uid = await authUid(req), ref = bookings.doc(bookingId(req));
    await db.runTransaction(async (tx) => {
      const b = (await tx.get(ref)).data();
      if (!b || b.status !== "pending" || b.offeredTo !== uid) return;
      tx.update(ref, { declinedBy: FV.arrayUnion(uid), offeredTo: FV.delete(),
        offerExpiresAt: FV.delete(), offerKind: FV.delete(), offerEtaMin: FV.delete() });
    });
    kick();
    return { ok: true };
  }));

  app.post("/rides/release", wrap("rides/release", async (req) => {
    const uid = await authUid(req), ref = bookings.doc(bookingId(req));
    const b = (await ref.get()).data();
    if (!b) throw fail(404, "not_found");
    if (b.driverId !== uid || b.status !== "queued") throw fail(409, "not_queued");
    await releaseQueued(ref, uid);
    kick();
    return { ok: true };
  }));

  if (ENABLED) {
    setInterval(tick, TICK_MS);
    console.log("Distribution des courses : ACTIVE");
  } else {
    console.log("Distribution des courses : désactivée (DISPATCH_ENABLED != true)");
  }
}
