// stops.js : arrêts intermédiaires (3 au maximum) entre le départ et la destination.
// Le client ajoute, retire ou réordonne ses arrêts (avant ou pendant la course) ;
// le prix est recalculé par le serveur sur le nouveau trajet, dans l'ordre choisi.
// Le chauffeur signale son arrivée à un arrêt puis son départ : 3 minutes gratuites, puis le tarif d'attente.
import { refRoute, quote, multiplierFor, roundStep, ll, haversine, P } from "./rides.js";

export const MAX_STOPS = 3;
const EDITABLE = ["pending", "queued", "accepted", "driver_arriving", "arrived", "waiting", "in_progress"];
const inCI = (p) => p.lat > 4 && p.lat < 11 && p.lng > -9 && p.lng < -2;
const same = (a, b) => Math.abs(a.lat - b.lat) < 1e-5 && Math.abs(a.lng - b.lng) < 1e-5;
const tsMs = (t) => (t && t.toMillis ? t.toMillis() : 0);

export default function mountStops(app, { admin, db }) {
  const FV = admin.firestore.FieldValue;
  const fail = (code, msg) => Object.assign(new Error(msg), { httpCode: code });
  const wrap = (name, fn) => async (req, res) => {
    try { await fn(req, res); }
    catch (e) {
      const code = e.httpCode || 500;
      if (code === 500) console.error(name, e);
      res.status(code).json({ error: code === 500 ? "server_error" : e.message });
    }
  };
  const uidOf = async (req) => {
    const h = req.headers.authorization || "";
    if (!h.startsWith("Bearer ")) throw fail(401, "not_signed_in");
    try { return (await admin.auth().verifyIdToken(h.slice(7))).uid; }
    catch (_) { throw fail(401, "session_expired"); }
  };
  const bookingRef = (id) => {
    id = String(id || "");
    if (!id || id.includes("/")) throw fail(400, "bad_booking");
    return db.collection("bookings").doc(id);
  };

  // Prix pour une nouvelle liste d'arrêts, au même niveau d'offre que la commande d'origine.
  async function priceFor(b, next) {
    const pick = ll(b.pickupLocation), dest = ll(b.destinationLocation);
    if (!pick || !dest) throw fail(409, "no_coordinates");
    const cur = (Array.isArray(b.stops) ? b.stops : []).map(ll).filter(Boolean);
    const [ra, rb] = await Promise.all([
      refRoute(pick, ...cur, dest),
      refRoute(pick, ...next.map((s) => ({ lat: s.lat, lng: s.lng })), dest),
    ]);
    const mult = multiplierFor(b.vehicleId);
    const qa = quote(ra.km, ra.min, mult, 1), qb = quote(rb.km, rb.min, mult, 1);
    const old = Number(b.estimatedPrice) || 0;
    let price = qa > 0 && old > 0 ? roundStep((old * qb) / qa, P.roundTo) : qb;
    price = Math.max(price, P.minimumFare * mult);
    return { price, km: Math.round(rb.km * 10) / 10, min: Math.round(rb.min) };
  }

  // Client : nouvelle liste d'arrêts (ajout, retrait, nouvel ordre). dryRun = devis sans rien changer.
  app.post("/rides/stops", wrap("rides/stops", async (req, res) => {
    const uid = await uidOf(req);
    const body = req.body || {};
    const ref = bookingRef(body.bookingId);
    const snap = await ref.get();
    if (!snap.exists) throw fail(404, "not_found");
    const b = snap.data();
    if (b.clientId !== uid) throw fail(403, "not_your_ride");
    if (!EDITABLE.includes(b.status)) throw fail(409, "not_editable");
    if (!Array.isArray(body.stops) || body.stops.length > MAX_STOPS) throw fail(400, "too_many_stops");
    const incoming = body.stops.map((s) => ({
      label: String((s && s.label) || "").trim().slice(0, 120) || "Arrêt",
      lat: Number(s && s.lat), lng: Number(s && s.lng),
    }));
    for (const s of incoming) {
      if (!Number.isFinite(s.lat) || !Number.isFinite(s.lng) || !inCI(s)) throw fail(400, "bad_stop");
    }
    // Les arrêts déjà atteints restent en tête, dans le même ordre.
    const cur = Array.isArray(b.stops) ? b.stops : [];
    const locked = cur.filter((s) => s && (s.status === "done" || s.arrivedAt));
    for (let i = 0; i < locked.length; i++) {
      if (!incoming[i] || !same(incoming[i], locked[i])) throw fail(409, "locked_stop");
    }
    const next = incoming.map((s, i) => (i < locked.length ? locked[i] : { ...s, status: "pending" }));
    const q = await priceFor(b, next);
    if (body.dryRun) {
      return res.json({ price: q.price, oldPrice: Number(b.estimatedPrice) || 0, km: q.km, min: q.min });
    }
    await db.runTransaction(async (tx) => {
      const x = (await tx.get(ref)).data();
      if (!x || !EDITABLE.includes(x.status) || (x.stopsVersion || 0) !== (b.stopsVersion || 0)) {
        throw fail(409, "changed");
      }
      tx.update(ref, {
        stops: next, estimatedPrice: q.price, stopsVersion: (b.stopsVersion || 0) + 1,
        stopsChangedAt: FV.serverTimestamp(), updatedAt: FV.serverTimestamp(),
      });
    });
    console.log("stops", ref.id.slice(0, 6), next.length, "arrêt(s), prix", q.price);
    res.json({ ok: true, price: q.price });
  }));

  // Chauffeur : arrivé à l'arrêt suivant (action "arrive") puis reparti ("leave").
  app.post("/rides/stops/progress", wrap("rides/stops/progress", async (req, res) => {
    const uid = await uidOf(req);
    const body = req.body || {};
    const action = String(body.action || "");
    if (!["arrive", "leave"].includes(action)) throw fail(400, "bad_action");
    const ref = bookingRef(body.bookingId);
    const out = await db.runTransaction(async (tx) => {
      const b = (await tx.get(ref)).data();
      if (!b) throw fail(404, "not_found");
      if (b.driverId !== uid) throw fail(403, "not_your_ride");
      if (b.status !== "in_progress") throw fail(409, "not_in_progress");
      const stops = (Array.isArray(b.stops) ? b.stops : []).map((s) => ({ ...s }));
      const i = stops.findIndex((s) => s && s.status !== "done");
      if (i < 0) throw fail(409, "no_stop");
      const s = stops[i], now = Date.now();
      if (action === "arrive") {
        if (s.arrivedAt) return { index: i, already: true };
        const dl = ll(b.driverLocation), at = tsMs(b.driverLocationUpdatedAt);
        if (dl && at && now - at < 180000 && haversine(dl, s) > 500) throw fail(409, "too_far");
        s.arrivedAt = now;
      } else {
        if (!s.arrivedAt) s.arrivedAt = now;
        s.status = "done";
        s.leftAt = now;
      }
      tx.update(ref, { stops, stopsVersion: (b.stopsVersion || 0) + 1, updatedAt: FV.serverTimestamp() });
      return { index: i };
    });
    res.json({ ok: true, ...out });
  }));


  // ─── Détection automatique des arrêts (position GPS du chauffeur) ───
  // Arrivée : chauffeur à moins de STOP_ARRIVE_M (80 m) de l'arrêt suivant.
  // Départ : chauffeur à plus de STOP_LEAVE_M (200 m) après au moins 30 s sur place.
  // Les boutons du chauffeur restent disponibles en secours. Coupure : STOP_AUTO=0.
  const AUTO = process.env.STOP_AUTO !== "0";
  const ARRIVE_M = Number(process.env.STOP_ARRIVE_M || 120);
  // Arrêt « frôlé » : le chauffeur est passé à moins de NEAR_M puis s'éloigne de PASS_M
  // en se rapprochant de la suite du trajet -> l'arrêt est validé quand même.
  const NEAR_M = Number(process.env.STOP_NEAR_M || 250);
  const PASS_M = Number(process.env.STOP_PASS_M || 250);
  const closest = new Map();
  const LEAVE_M = Number(process.env.STOP_LEAVE_M || 200);
  const MIN_DWELL_MS = 30000;
  const autoBusy = new Set();
  async function autoStop(ref) {
    if (autoBusy.has(ref.id)) return;
    autoBusy.add(ref.id);
    try {
      const done = await db.runTransaction(async (tx) => {
        const b = (await tx.get(ref)).data();
        if (!b || b.status !== "in_progress") return null;
        const stops = (Array.isArray(b.stops) ? b.stops : []).map((s) => ({ ...s }));
        const i = stops.findIndex((s) => s && s.status !== "done");
        if (i < 0) return null;
        const dl = ll(b.driverLocation), at = tsMs(b.driverLocationUpdatedAt), now = Date.now();
        const s = stops[i], pt = ll(s);
        if (!dl || !pt || !at || now - at > 120000) return null;
        const d = haversine(dl, pt);
        const key = `${ref.id}:${i}:${pt.lat.toFixed(5)},${pt.lng.toFixed(5)}`;
        const prev = closest.get(key);
        if (!prev || d < prev.d) closest.set(key, { d, at: now });
        if (closest.size > 2000) closest.clear();
        const best = closest.get(key) || { d, at: now };
        let what;
        if (!s.arrivedAt) {
          if (d <= ARRIVE_M) {
            s.arrivedAt = now;
            s.autoArrived = true;
            what = "arrivé";
          } else {
            const nx = (i + 1 < stops.length ? ll(stops[i + 1]) : null) || ll(b.destinationLocation);
            const towardNext = !nx || haversine(dl, nx) < haversine(pt, nx);
            if (!(best.d <= NEAR_M && d >= best.d + PASS_M && towardNext)) return null;
            s.arrivedAt = best.at;
            s.status = "done";
            s.leftAt = now;
            s.autoArrived = true;
            s.autoLeft = true;
            s.autoPassed = true;
            s.closestM = Math.round(best.d);
            closest.delete(key);
            what = `validé (passé à ${Math.round(best.d)} m)`;
          }
        } else {
          if (d < LEAVE_M || now - Number(s.arrivedAt) < MIN_DWELL_MS) return null;
          s.status = "done";
          s.leftAt = now;
          s.autoLeft = true;
          closest.delete(key);
          what = "reparti";
        }
        tx.update(ref, { stops, stopsVersion: (b.stopsVersion || 0) + 1, updatedAt: FV.serverTimestamp() });
        return `${i + 1} ${what} (${Math.round(d)} m)`;
      });
      if (done) console.log("stops auto", ref.id.slice(0, 6), "arrêt", done);
    } catch (e) {
      console.error("stops auto", ref.id.slice(0, 6), e.message);
    } finally {
      autoBusy.delete(ref.id);
    }
  }
  if (AUTO) {
    db.collection("bookings").where("status", "==", "in_progress").onSnapshot(
      (snap) => snap.docChanges().forEach((c) => {
        if (c.type === "removed") return;
        const b = c.doc.data();
        if (Array.isArray(b.stops) && b.stops.some((s) => s && s.status !== "done")) autoStop(c.doc.ref);
      }),
      (err) => console.error("stops auto: écoute", err.message),
    );
  }

  console.log("stops: actif", AUTO ? "(détection auto)" : "");
}
