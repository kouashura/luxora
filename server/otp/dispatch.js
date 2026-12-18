// dispatch.js : choix du chauffeur + course en file d'attente
import { bookingCategory, driverCategory } from "./vehicles.js";
import { getLoyalty } from "./loyalty.js";

const ACTIVE = ["accepted", "driver_arriving", "arrived", "waiting", "in_progress"];
const OFFER_MS = 20000;
const WIDEN_AFTER_MS = 60000;
const BROADCAST_AFTER_MS = 90000;
const GIVEUP_MS = Number(process.env.SEARCH_MAX_MIN || 8) * 60000;     // recherche max, même avec des chauffeurs autour
const NO_DRIVER_MS = Number(process.env.NO_DRIVER_MIN || 2) * 60000;  // personne dans 15 km pendant ce délai : arrêt
const QUEUE_MAX_MS = 25 * 60000;
const R1 = 3, R2 = 8, R3 = 15;
const FRESH_FREE = Number(process.env.FRESH_FREE_MIN || 15) * 60000, FRESH_BUSY = 120000;
const KMH = 25, DETOUR = 1.3;
const CHAIN_NEAR_KM = 1.5, CHAIN_PICKUP_KM = 2.5, CHAIN_SLACK_MIN = 2;
const CHAIN_FAR_KM = 6;
const MIN_BAL_DEFAULT = Number(process.env.MIN_BALANCE_DEFAULT || 1000);
// Score validé : 70 % proximité + 30 % qualité (note, points 30 jours, taux d'acceptation).
const W = { prox: 0.7, q: 0.3 };
const FAV_ETA_MIN = 10, VIP_ETA_MIN = 10;

const ms = (t) => (t && t.toMillis ? t.toMillis() : typeof t === "number" ? t : 0);
const rad = (d) => (d * Math.PI) / 180;
function pt(v) {
  if (!v) return null;
  const lat = v.latitude ?? v._latitude ?? v.lat;
  const lng = v.longitude ?? v._longitude ?? v.lng ?? v.lon;
  return typeof lat === "number" && typeof lng === "number" ? { lat, lng } : null;
}
function pickupOf(b) {
  for (const k of ["pickupLocation", "pickupLatLng", "pickupCoordinates", "pickupGeo", "origin"]) {
    const p = pt(b[k]);
    if (p) return p;
  }
  return null;
}
function hav(a, b) {
  const dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
  const x = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 6371 * 2 * Math.asin(Math.sqrt(x));
}
const etaMin = (km) => ((km * DETOUR) / KMH) * 60;

const clamp01 = (x) => Math.max(0, Math.min(1, x));
function score(d, prox, idleMs, sc, maxPts) {
  const st = d.stats || {};
  sc = sc || {};
  const n = Number(d.ratingCount || 0), sum = Number(d.ratingSum || 0);
  const note = Number(sc.ratedCount) > 0 ? Number(sc.ratingAvg) || 0 : (sum + 4.6 * 5) / (n + 5);
  const rel = Math.min(1, ((st.accepts || 0) + 3) / ((st.offers || 0) + 4));
  const pts = clamp01((Number(sc.points30) || 0) / Math.max(1, maxPts || 1));
  const q = 0.5 * clamp01((note - 3) / 2) + 0.3 * pts + 0.2 * rel;
  return W.prox * prox + W.q * q;
}

const VMODE = process.env.VEHICLE_MATCH || "enforce"; // off | log | enforce
const _vlog = new Map();
function vehicleOk(b, d, uid) {
  if (VMODE === "off") return true;
  const now = Date.now();
  const need = bookingCategory(b);
  if (!need) {
    const k = "?" + (b && b.vehicleId);
    if (now - (_vlog.get(k) || 0) > 600000) {
      _vlog.set(k, now);
      console.log("dispatch véhicule: vehicleId non reconnu :", b && b.vehicleId, "(aucun filtre)");
    }
    return true;
  }
  const have = driverCategory(d);
  if (have === need) return true;
  const k = uid + ">" + need + ">" + have;
  if (now - (_vlog.get(k) || 0) > 60000) {
    _vlog.set(k, now);
    console.log("dispatch véhicule:", VMODE === "enforce" ? "EXCLU" : "(test) serait exclu", uid.slice(0, 6), "| chauffeur:", have || "non classé", "| demande:", need);
  }
  return VMODE !== "enforce";
}

function candidates(b, st, R, excl, now) {
  const p = pickupOf(b);
  const free = [], chain = [];
  for (const doc of st.drivers) {
    const d = doc.data(), uid = doc.id;
    if (excl.has(uid) || st.queuedBy.has(uid)) continue;
    if (d.kycStatus !== "approved") continue;
    if (d.status === "offDuty") continue;
    if (d.deleted === true) continue;
    if (String(d.phoneNumber || "").length < 10 || String(d.vehiclePlate || "").length < 4) continue;
    if (Number(d.walletBalance || 0) < Number(d.walletMinBalance ?? MIN_BAL_DEFAULT)) continue;
    if (!vehicleOk(b, d, uid)) continue;
    const loc = pt(d.location);
    if (!loc) continue;
    const age = now - Math.max(ms(d.locationUpdatedAt), ms(d.onlineAt));
    const idle = now - Math.max(ms(d.stats && d.stats.lastAcceptedAt), ms(d.onlineAt));
    const a = st.activeBy.get(uid);
    if (!a) {
      if (age > FRESH_FREE) continue;
      const km = p ? hav(loc, p) : 0;
      if (km > R) continue;
      free.push({ uid, km, score: score(d, 1 - km / R, idle, st.scores && st.scores.get(uid), st.maxPts) });
    } else if (p && a.status === "in_progress") {
      if (age > FRESH_BUSY) continue;
      const dest = pt(a.destinationLocation);
      if (!dest) continue;
      const toDest = hav(loc, dest), dp = hav(dest, p);
      if (toDest > CHAIN_NEAR_KM || dp > CHAIN_PICKUP_KM) continue;
      const eq = toDest + dp;
      if (eq > R) continue;
      chain.push({ uid, km: eq, chain: true, score: score(d, 1 - eq / R, idle, st.scores && st.scores.get(uid), st.maxPts) });
    }
  }
  const bestFree = free.length ? Math.min(...free.map((x) => x.km)) : Infinity;
  const okChain = chain.filter((c) => etaMin(c.km) <= etaMin(bestFree) + CHAIN_SLACK_MIN);
  return [...free, ...okChain].sort((x, y) => y.score - x.score);
}

function needs(b) {
  const now = Date.now();
  if (b.dispatchPhase === "expired") return false;
  if (b.dispatchPhase === "broadcast") {
    return now - (ms(b.dispatchStartedAt) || now) > GIVEUP_MS;
  }
  const cur = (b.offered || [])[0];
  if (!cur) return true;
  if (ms(b.offerExpiresAt) <= now) return true;
  return (b.declinedBy || []).includes(cur);
}

const _lastLog = new Map();
function explainOnce(id, b, st, now) {
  if (now - (_lastLog.get(id) || 0) < 30000) return;
  _lastLog.set(id, now);
  const p = pickupOf(b);
  console.log("dispatch", id, "AUCUN candidat | départ:", p ? p.lat.toFixed(4) + "," + p.lng.toFixed(4) : "COORDONNÉES INTROUVABLES (clés: " + Object.keys(b).filter((k) => /pick|origin|loc/i.test(k)).join("/") + ")", "| chauffeurs en ligne:", st.drivers.length);
  for (const doc of st.drivers) {
    const d = doc.data(), why = [];
    if (d.kycStatus !== "approved") why.push("kyc=" + d.kycStatus);
    if (d.deleted === true) why.push("compte désactivé");
    if (String(d.phoneNumber || "").length < 10) why.push("téléphone manquant");
    if (String(d.vehiclePlate || "").length < 4) why.push("plaque manquante");
    { const need = bookingCategory(b), have = driverCategory(d); if (need && have !== need) why.push("véhicule " + (have || "non classé") + " ≠ " + need); }
    if (Number(d.walletBalance || 0) < Number(d.walletMinBalance ?? MIN_BAL_DEFAULT)) why.push("solde " + (d.walletBalance || 0));
    const loc = pt(d.location);
    if (!loc) why.push("pas de position");
    else {
      if (p) why.push("distance " + hav(loc, p).toFixed(1) + " km");
      const mins = Math.round((now - Math.max(ms(d.locationUpdatedAt), ms(d.onlineAt))) / 60000);
      why.push(mins > 15 ? "POSITION TROP ANCIENNE (" + mins + " min)" : "position " + mins + " min");
    }
    if (st.activeBy.has(doc.id)) { const a = st.activeBy.get(doc.id); why.push("EN COURSE sur " + a.id + " (statut " + a.status + ")"); }
    console.log("  -", doc.id.slice(0, 6), why.join(", ") || "éligible ?");
  }
}

export function mountDispatch(app, { admin, db }) {
  if (process.env.DISPATCH_ENABLED === "0") { console.log("dispatch: désactivé"); return; }
  const FV = admin.firestore.FieldValue, TS = admin.firestore.Timestamp, GP = admin.firestore.GeoPoint;
  const activeBy = new Map(), queuedBy = new Map(), queuedDocs = new Map(), pendingDocs = new Map();
  const ready = { a: false, q: false };
  const locks = new Set();
  let drvCache = { t: 0, docs: [] };

  async function getDrivers() {
    if (Date.now() - drvCache.t < 3000) return drvCache.docs;
    const s = await db.collection("drivers").where("isOnline", "==", true).limit(400).get();
    drvCache = { t: Date.now(), docs: s.docs };
    return s.docs;
  }
  // Scores chauffeurs (driverScores) des chauffeurs en ligne, rafraîchis chaque minute.
  let scCache = { t: 0, map: new Map(), max: 1 };
  async function getScores(docs) {
    if (Date.now() - scCache.t < 60000 && docs.every((x) => scCache.map.has(x.id))) return scCache;
    const map = new Map();
    if (docs.length) {
      const snaps = await db.getAll(...docs.map((x) => db.collection("driverScores").doc(x.id)));
      for (const s of snaps) map.set(s.id, s.exists ? s.data() : {});
    }
    let max = 1;
    for (const v of map.values()) max = Math.max(max, Number(v.points30) || 0);
    scCache = { t: Date.now(), map, max };
    return scCache;
  }
  // Niveau fidélité et chauffeurs favoris du client, gardés une minute.
  const cliCache = new Map();
  async function clientPrefs(clientId) {
    if (!clientId) return { tier: "silver", favs: new Set() };
    const c = cliCache.get(clientId);
    if (c && Date.now() - c.t < 60000) return c;
    const [l, f] = await Promise.all([
      db.collection("loyalty").doc(clientId).get().catch(() => null),
      db.collection("users").doc(clientId).collection("favorite_drivers").limit(20).get().catch(() => null),
    ]);
    const v = { t: Date.now(), tier: (l && l.exists && l.data().tier) || "silver",
      favs: new Set(f ? f.docs.map((x) => x.id) : []) };
    cliCache.set(clientId, v);
    if (cliCache.size > 500) cliCache.delete(cliCache.keys().next().value);
    return v;
  }

  const outcome = (uid, declined) => {
    if (!declined) getLoyalty(admin, db).ignored(uid);
    return db.collection("drivers").doc(uid)
      .update({ [declined ? "stats.declines" : "stats.timeouts"]: FV.increment(1) }).catch(() => {});
  };

  async function commit(ref, b, patch) {
    try {
      await db.runTransaction(async (tx) => {
        const x = (await tx.get(ref)).data();
        if (!x || x.status !== "pending" || (x.dispatchSeq || 0) !== (b.dispatchSeq || 0)) throw new Error("stale");
        tx.update(ref, { ...patch, dispatchSeq: (b.dispatchSeq || 0) + 1 });
      });
      return true;
    } catch (e) {
      if (e.message !== "stale") console.error("dispatch commit", e.message);
      return false;
    }
  }

  // Fin de recherche : le client voit « Aucun chauffeur disponible ».
  async function noDriver(ref, b, why) {
    const ok = await commit(ref, b, {
      status: "cancelled", cancelledBy: "system", cancelReason: "no_driver", cancelDetail: why,
      cancelledAt: FV.serverTimestamp(), updatedAt: FV.serverTimestamp(),
      dispatchPhase: "expired", offered: [], offerExpiresAt: null,
    });
    if (ok) console.log("dispatch", ref.id, "aucun chauffeur ->", why);
    return ok;
  }

  // Complète la course avec le nom du client et une vraie adresse de départ.
  async function clientInfo(b) {
    const extra = {};
    try {
      if (!b.clientName && b.clientId) {
        const u = (await db.collection("users").doc(b.clientId).get()).data() || {};
        let name = String(u.fullName || u.displayName || u.name ||
          `${u.firstName || ""} ${u.lastName || ""}`).trim();
        if (!name) {
          const rec = await admin.auth().getUser(b.clientId).catch(() => null);
          name = String((rec && rec.displayName) || "").trim();
        }
        if (name) extra.clientName = name;
      }
    } catch (e) { console.error("dispatch clientInfo nom", e.message); }
    try {
      const p = pickupOf(b);
      const vague = !b.pickupAddress &&
        (!b.pickup || /^position actuelle$/i.test(String(b.pickup).trim()));
      const token = process.env.MAPBOX_TOKEN || "";
      if (vague && p && token) {
        const url = "https://api.mapbox.com/geocoding/v5/mapbox.places/" +
          `${p.lng},${p.lat}.json?language=fr&limit=1&access_token=${token}`;
        const r = await fetch(url, { signal: AbortSignal.timeout(4000) });
        if (r.ok) {
          const f = ((await r.json()).features || [])[0];
          if (f && f.place_name) extra.pickupAddress = String(f.place_name);
        }
      }
    } catch (e) { console.error("dispatch clientInfo adresse", e.message); }
    return extra;
  }

  async function advance(id) {
    if (!ready.a || !ready.q || locks.has(id)) return;
    locks.add(id);
    try {
      const ref = db.collection("bookings").doc(id);
      const b = (await ref.get()).data();
      if (b && b.status === "pending" && b.clientPhone) {
        // Le numéro du client ne reste jamais sur une course remise en recherche.
        await ref.update({ clientPhone: FV.delete() }).catch(() => {});
      }
      if (!b || b.status !== "pending" || !needs(b)) return;
      const now = Date.now();
      if (!b.dispatchStartedAt) {
        await commit(ref, b, { dispatchStartedAt: TS.now(), dispatchPhase: "searching", offered: [], tried: [], ...(await clientInfo(b)) });
        return;
      }
      const age = now - ms(b.dispatchStartedAt);
      if (age > GIVEUP_MS) { await noDriver(ref, b, "delai_depasse"); return; }
      const declined = new Set(b.declinedBy || []), tried = new Set(b.tried || []);
      const prev = (b.offered || [])[0];
      const drv = await getDrivers(), sc = await getScores(drv);
      const st = { drivers: drv, activeBy, queuedBy, scores: sc.map, maxPts: sc.max };
      // Aucun chauffeur éligible dans 15 km : on chronomètre, et on arrête après NO_DRIVER_MS.
      const empty = async () => {
        if (candidates(b, st, R3, declined, now).length) {
          if (b.noDriverSince) await commit(ref, b, { noDriverSince: null });
          return false;
        }
        if (!ms(b.noDriverSince)) { await commit(ref, b, { noDriverSince: TS.now() }); return false; }
        if (now - ms(b.noDriverSince) >= NO_DRIVER_MS) return noDriver(ref, b, "personne_autour");
        return false;
      };
      if (age >= BROADCAST_AFTER_MS) {
        const all = candidates(b, st, R3, declined, now).slice(0, 30);
        if (!all.length) { await empty(); return; }
        if (await commit(ref, b, { dispatchPhase: "broadcast", offered: all.map((c) => c.uid), offerExpiresAt: null })) {
          console.log("dispatch", id, "diffusion à", all.length);
        }
        return;
      }
      const excl = new Set([...declined, ...tried]);
      const radii = tried.size >= 5 || age >= WIDEN_AFTER_MS ? [R2] : [R1, R2];
      let list = [];
      for (const R of radii) { list = candidates(b, st, R, excl, now); if (list.length) break; }
      if (!list.length) {
        explainOnce(id, b, st, now);
        if (await empty()) return;
        if (prev && (await commit(ref, b, { offered: [], offerExpiresAt: null }))) outcome(prev, declined.has(prev));
        return;
      }
      // 1) Chauffeur favori à 10 min ou moins : il reçoit l'offre seul en premier.
      // 2) Client Or/Black : chauffeurs Or/Platine à 10 min ou moins en priorité.
      const prefs = await clientPrefs(b.clientId);
      let favPick = false;
      if (!b.favTried && prefs.favs.size) {
        const fav = candidates(b, st, R2, excl, now)
          .filter((x) => prefs.favs.has(x.uid) && etaMin(x.km) <= FAV_ETA_MIN);
        if (fav.length) { list = fav; favPick = true; }
      }
      if (!favPick && (prefs.tier === "gold" || prefs.tier === "black")) {
        const sets = prefs.tier === "black" ? [["platine"], ["platine", "or"]] : [["platine", "or"]];
        for (const set of sets) {
          const vip = list.filter((x) => set.includes((st.scores.get(x.uid) || {}).level) && etaMin(x.km) <= VIP_ETA_MIN);
          if (vip.length) { list = vip; break; }
        }
      }
      const c = list[0];
      const ok = await commit(ref, b, {
        dispatchPhase: "searching", offered: [c.uid], offerIsFavorite: favPick,
        ...(b.favTried ? {} : { favTried: true }),
        offerExpiresAt: TS.fromMillis(now + OFFER_MS),
        tried: FV.arrayUnion(c.uid), offerIsChain: !!c.chain, offerEtaMin: Math.round(etaMin(c.km)),
      });
      if (ok) {
        console.log("dispatch", id, "->", c.uid, c.chain ? "(file)" : "", "score", c.score.toFixed(2), "| demande:", bookingCategory(b) || "?");
        db.collection("drivers").doc(c.uid).update({ "stats.offers": FV.increment(1) }).catch(() => {});
        if (prev) outcome(prev, declined.has(prev));
      }
    } catch (e) {
      console.error("dispatch advance", id, e.message);
    } finally {
      locks.delete(id);
    }
  }

  async function promote(qid) {
    try {
      const ref = db.collection("bookings").doc(qid);
      await db.runTransaction(async (tx) => {
        const b = (await tx.get(ref)).data();
        if (!b || b.status !== "queued") return;
        const dref = db.collection("drivers").doc(b.driverId);
        const d = (await tx.get(dref)).data() || {};
        const act = await tx.get(db.collection("bookings").where("driverId", "==", b.driverId).where("status", "in", ACTIVE).limit(1));
        if (!act.empty) return;
        const up = { status: "accepted", acceptedAt: FV.serverTimestamp(), promotedAt: FV.serverTimestamp(), updatedAt: FV.serverTimestamp() };
        const loc = pt(d.location);
        const pu = pickupOf(b);
        if (loc && pu && hav(loc, pu) > CHAIN_FAR_KM) {
          // Le chauffeur a fini trop loin du client : la course est relâchée.
          const del = FV.delete();
          tx.update(ref, {
            status: "pending", driverId: del, driverName: del, driverPhone: del, driverVehicle: del,
            driverPlate: del, driverBrand: del, driverColor: del, driverRating: del, clientPhone: del, queuedAt: del,
            driverLocation: del, driverLocationUpdatedAt: del,
            declinedBy: FV.arrayUnion(b.driverId),
            offered: [], tried: [], dispatchPhase: "searching", dispatchStartedAt: TS.now(),
            dispatchSeq: (b.dispatchSeq || 0) + 1, updatedAt: FV.serverTimestamp(),
          });
          console.log("dispatch: course en file relâchée (chauffeur trop loin)", qid);
          return;
        }
        if (loc) { up.driverLocation = new GP(loc.lat, loc.lng); up.driverLocationUpdatedAt = FV.serverTimestamp(); }
        tx.update(ref, up);
      });
    } catch (e) { console.error("dispatch promote", qid, e.message); }
  }
  function sweepQueued() {
    if (!ready.a || !ready.q) return;
    for (const [id, b] of queuedDocs) if (!activeBy.has(b.driverId)) promote(id);
  }
  async function release(id, b) {
    const del = FV.delete();
    await db.collection("bookings").doc(id).update({
      status: "pending", driverId: del, driverName: del, driverPhone: del, driverVehicle: del,
      driverPlate: del, driverBrand: del, driverColor: del, driverRating: del, clientPhone: del, queuedAt: del,
      offered: [], tried: [], dispatchPhase: "searching", dispatchStartedAt: TS.now(),
      dispatchSeq: (b.dispatchSeq || 0) + 1,
    }).catch((e) => console.error("dispatch release", e.message));
  }
  async function mirror() {
    for (const [id, b] of queuedDocs) {
      const d = (await db.collection("drivers").doc(b.driverId).get()).data();
      const loc = pt(d && d.location);
      if (loc) await db.collection("bookings").doc(id).update({ driverLocation: new GP(loc.lat, loc.lng), driverLocationUpdatedAt: FV.serverTimestamp() }).catch(() => {});
    }
  }
  async function sweepDays() {
    const today = new Date().toISOString().slice(0, 10);
    const cut = new Date(Date.now() - 14 * 864e5).toISOString().slice(0, 10);
    for (const doc of await getDrivers()) {
      const days = (doc.data().stats && doc.data().stats.days) || [];
      if (!days.includes(today)) await doc.ref.update({ "stats.days": [...days.filter((x) => x >= cut), today] }).catch(() => {});
    }
  }
  async function countRating(id) {
    try {
      const ref = db.collection("bookings").doc(id);
      await db.runTransaction(async (tx) => {
        const b = (await tx.get(ref)).data();
        if (!b || b.ratingCounted || b.status !== "completed" || typeof b.rating !== "number" || !b.driverId) return;
        const dref = db.collection("drivers").doc(b.driverId);
        const d = (await tx.get(dref)).data() || {};
        const r = Math.max(1, Math.min(5, b.rating));
        const sum = Number(d.ratingSum || 0) + r, n = Number(d.ratingCount || 0) + 1;
        tx.set(dref, { ratingSum: sum, ratingCount: n, rating: Math.round((sum / n) * 100) / 100 }, { merge: true });
        tx.update(ref, { ratingCounted: true });
      });
    } catch (e) { console.error("dispatch rating", e.message); }
  }

  const moveTrack = new Map(); // course -> dernière position connue et depuis quand
  async function cleanStale() {
    const now = Date.now();
    const seen = new Set();
    const scale = Number(process.env.IDLE_SCALE) || 1; // test : 0.05 = 20 fois plus court
    const rad = (x) => (x * Math.PI) / 180;
    const meters = (a, b, c, d) => {
      const dLat = rad(c - a), dLng = rad(d - b);
      const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a)) * Math.cos(rad(c)) * Math.sin(dLng / 2) ** 2;
      return 6371000 * 2 * Math.asin(Math.sqrt(h));
    };
    // minutes d'immobilité avant annulation, selon le statut
    const LIMIT_MIN = { accepted: 60, driver_arriving: 60, arrived: 60, waiting: 60, in_progress: 120 };
    for (const [, b] of activeBy) {
      seen.add(b.id);
      const loc = b.driverLocation || {};
      const lat = Number(loc.latitude ?? loc._latitude);
      const lng = Number(loc.longitude ?? loc._longitude);
      const hasPos = Number.isFinite(lat) && Number.isFinite(lng);
      const t = moveTrack.get(b.id);
      if (!t || (hasPos && (!Number.isFinite(t.lat) || meters(lat, lng, t.lat, t.lng) > 100))) {
        moveTrack.set(b.id, { lat: hasPos ? lat : NaN, lng: hasPos ? lng : NaN, since: now });
        continue;
      }
      if (b.pausedAt) { t.since = now; continue; } // pause demandée par le client
      const limitMin = LIMIT_MIN[String(b.status || "")];
      if (!limitMin || now - t.since < limitMin * scale * 60 * 1000) continue;
      try {
        const ref = db.collection("bookings").doc(b.id);
        await db.runTransaction(async (tx) => {
          const cur = await tx.get(ref);
          const st = cur.exists ? cur.data().status : null;
          if (!LIMIT_MIN[st]) return; // déjà terminée ou annulée entre-temps
          tx.update(ref, {
            status: "cancelled", cancelledBy: "system", cancelReason: "idle",
            updatedAt: FV.serverTimestamp(),
          });
        });
        moveTrack.delete(b.id);
        console.log("dispatch: course immobile annulée", b.id, b.status);
      } catch (e) {
        console.error("dispatch: annulation impossible", b.id, e.message);
      }
    }
    for (const id of [...moveTrack.keys()]) if (!seen.has(id)) moveTrack.delete(id);
  }

  const onErr = (n) => (e) => console.error("dispatch listener", n, e.message);
  db.collection("bookings").where("status", "in", ACTIVE).onSnapshot((s) => {
    activeBy.clear();
    s.docs.forEach((d) => { const b = d.data(); if (b.driverId) activeBy.set(b.driverId, { id: d.id, ...b }); });
    ready.a = true; sweepQueued();
  }, onErr("active"));
  db.collection("bookings").where("status", "==", "queued").onSnapshot((s) => {
    queuedDocs.clear(); queuedBy.clear();
    s.docs.forEach((d) => { const b = d.data(); queuedDocs.set(d.id, b); if (b.driverId) queuedBy.set(b.driverId, d.id); });
    ready.q = true; sweepQueued();
  }, onErr("queued"));
  db.collection("bookings").where("status", "==", "pending").onSnapshot((s) => {
    pendingDocs.clear();
    s.docs.forEach((d) => pendingDocs.set(d.id, d.data()));
    for (const ch of s.docChanges()) {
      if (ch.type === "removed") {
        const old = ch.doc.data();
        db.collection("bookings").doc(ch.doc.id).get().then((x) => {
          const b = x.data();
          if (b && (b.status === "accepted" || b.status === "queued") && b.driverId && (old.offered || []).includes(b.driverId)) {
            db.collection("drivers").doc(b.driverId)
              .update({ "stats.accepts": FV.increment(1), "stats.lastAcceptedAt": TS.now() }).catch(() => {});
          }
        }).catch(() => {});
      } else if (needs(ch.doc.data())) advance(ch.doc.id);
    }
  }, onErr("pending"));
  db.collection("bookings").where("ratedAt", ">", TS.fromMillis(Date.now() - 7 * 864e5)).onSnapshot((s) => {
    s.docChanges().forEach((ch) => {
      if (ch.type === "removed") return;
      const b = ch.doc.data();
      if (typeof b.rating === "number" && b.driverId && !b.ratingCounted) {
        countRating(ch.doc.id).then(() => getLoyalty(admin, db).onRating(ch.doc.id));
      }
    });
  }, onErr("ratings"));

  let tick = 0;
  setInterval(() => {
    tick++;
    for (const [id, b] of pendingDocs) if (needs(b)) advance(id);
    for (const [id, b] of queuedDocs) if (Date.now() - ms(b.queuedAt) > QUEUE_MAX_MS) release(id, b);
    if (tick % 3 === 0) mirror().catch(() => {});
    if (tick % 60 === 1) sweepDays().catch(() => {});
    if (tick % 60 === 7) cleanStale().catch(() => {});
  }, 5000);

  app.post("/rides/queue", async (req, res) => {
    try {
      const m = /^Bearer (.+)$/.exec(req.headers.authorization || "");
      if (!m) return res.status(401).json({ error: "not_signed_in" });
      let uid;
      try { uid = (await admin.auth().verifyIdToken(m[1])).uid; }
      catch { return res.status(401).json({ error: "not_signed_in" }); }
      const bookingId = String((req.body && req.body.bookingId) || "");
      if (!bookingId) return res.status(400).json({ error: "bad_request", message: "Course invalide." });
      const fail = (message) => { const e = new Error(message); e.user = true; throw e; };
      await db.runTransaction(async (tx) => {
        const bref = db.collection("bookings").doc(bookingId), dref = db.collection("drivers").doc(uid);
        const [bs, ds, act, qd] = await Promise.all([
          tx.get(bref), tx.get(dref),
          tx.get(db.collection("bookings").where("driverId", "==", uid).where("status", "in", ACTIVE).limit(2)),
          tx.get(db.collection("bookings").where("driverId", "==", uid).where("status", "==", "queued").limit(1)),
        ]);
        const b = bs.data(), d = ds.data() || {};
        if (!b || b.status !== "pending") fail("Cette course n'est plus disponible.");
        if (!(b.offered || []).includes(uid) || (b.declinedBy || []).includes(uid)) fail("Cette course ne vous est pas proposée.");
        if (ms(b.offerExpiresAt) && ms(b.offerExpiresAt) + 5000 < Date.now()) fail("Offre expirée.");
        if (act.size !== 1 || act.docs[0].data().status !== "in_progress") fail("Vous devez être en course pour réserver la suivante.");
        if (!qd.empty) fail("Vous avez déjà une course en attente.");
        if (d.kycStatus !== "approved" || d.deleted === true) fail("Compte non validé.");
        if (Number(d.walletBalance || 0) < Number(d.walletMinBalance ?? MIN_BAL_DEFAULT)) fail("Solde insuffisant : rechargez votre portefeuille.");
        if (!vehicleOk(b, d, uid)) fail("Cette course demande un autre type de véhicule.");
        const loc = pt(d.location), cur = act.docs[0].data();
        const dest = pt(cur.destinationLocation), p = pickupOf(b);
        if (!loc || !dest || !p || Date.now() - ms(d.locationUpdatedAt) > FRESH_BUSY) fail("Position indisponible. Réessayez.");
        if (hav(loc, dest) > CHAIN_NEAR_KM * 1.2 || hav(dest, p) > CHAIN_PICKUP_KM * 1.2) fail("Vous êtes trop loin de la destination pour réserver cette course.");
        let name = `${d.firstName || ""} ${d.lastName || ""}`.trim() || String(d.fullName || "").trim();
        const up = {
          driverId: uid, status: "queued", queuedAt: FV.serverTimestamp(), offered: [], updatedAt: FV.serverTimestamp(),
          driverLocation: new GP(loc.lat, loc.lng), driverLocationUpdatedAt: FV.serverTimestamp(),
        };
        if (name) up.driverName = name;
        if (d.phoneNumber) up.driverPhone = d.phoneNumber;
        if (d.vehicleModel) up.driverVehicle = d.vehicleModel;
        if (d.vehiclePlate) up.driverPlate = d.vehiclePlate;
        if (d.vehicleBrand) up.driverBrand = d.vehicleBrand;
        if (d.vehicleColor) up.driverColor = d.vehicleColor;
        if (typeof d.rating === "number") up.driverRating = d.rating;
        tx.update(bref, up);
      });
      res.json({ ok: true });
    } catch (e) {
      if (e.user) return res.status(409).json({ error: "refused", message: e.message });
      console.error("rides/queue", e.message);
      res.status(500).json({ error: "server", message: "Impossible de réserver la course. Réessayez." });
    }
  });
  // Le client relance une recherche terminée sans chauffeur (même course, même prix).
  app.post("/rides/retry", async (req, res) => {
    try {
      const m = /^Bearer (.+)$/.exec(req.headers.authorization || "");
      if (!m) return res.status(401).json({ error: "not_signed_in" });
      let uid;
      try { uid = (await admin.auth().verifyIdToken(m[1])).uid; }
      catch { return res.status(401).json({ error: "not_signed_in" }); }
      const bookingId = String((req.body && req.body.bookingId) || "");
      if (!bookingId || bookingId.includes("/")) return res.status(400).json({ error: "bad_request" });
      const ref = db.collection("bookings").doc(bookingId);
      const out = await db.runTransaction(async (tx) => {
        const b = (await tx.get(ref)).data();
        if (!b || b.clientId !== uid) return "not_yours";
        if (b.status === "pending") return "ok";
        if (b.status !== "cancelled" || b.cancelReason !== "no_driver") return "not_retryable";
        if ((b.retries || 0) >= 3) return "too_many";
        if (ms(b.createdAt) && Date.now() - ms(b.createdAt) > 3600000) return "too_old";
        const del = FV.delete();
        tx.update(ref, {
          status: "pending", cancelledBy: del, cancelReason: del, cancelDetail: del, cancelledAt: del,
          dispatchPhase: del, dispatchStartedAt: del, noDriverSince: del, favTried: del,
          offered: [], tried: [], declinedBy: [], offerExpiresAt: null,
          retries: FV.increment(1), dispatchSeq: (b.dispatchSeq || 0) + 1, updatedAt: FV.serverTimestamp(),
        });
        return "ok";
      });
      if (out !== "ok") return res.status(409).json({ error: out });
      res.json({ ok: true });
    } catch (e) {
      console.error("rides/retry", e.message);
      res.status(500).json({ error: "server" });
    }
  });
  console.log("dispatch: actif");
}
export default mountDispatch;
