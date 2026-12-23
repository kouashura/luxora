// pricing.js : prix intelligent premium, calculé par le serveur et garanti 5 minutes.
// Prix = (prise en charge + km + minutes + minutes de bouchon) × gamme × majoration (+ aéroport).
// Majoration = heure × demande locale × pluie × jour spécial, plafonnée (×1,8 ; ×1,3 pour Or et Black).
// Réglages : CFG ci-dessous, surchargeables par le document Firestore config/pricing.
import { P, roundStep, ll, haversine, multiplierFor } from "./rides.js";

const MAPBOX = process.env.MAPBOX_TOKEN || "";
const CLASSES = ["berline", "suv", "van", "prestige", "limousine"];
const BASE_CFG = {
  baseFare: P.baseFare, perKm: P.perKm, perMinute: P.perMinute, minimumFare: P.minimumFare,
  jamPerMinute: 30, freeFlowKmh: 32, roundTo: 100,
  maxSurge: 1.8, loyalCap: 1.3,
  peak: 1.2, night: 1.15, weekendNight: 1.25, rain: 1.15, rainMm: 0.5,
  airportFee: 1000, airport: { lat: 5.2614, lng: -3.9263 }, airportRadiusM: 1500,
  longFromKm: 25, longExtra: 0.2,
  demandRadiusM: 4000, demandWindowMin: 10,
  quoteTtlMin: 5, acceptQuoteMin: 30, offerMin: P.offerMin, offerMax: P.offerMax,
  // Jours spéciaux (date "MM-JJ" ou "AAAA-MM-JJ" -> majoration), à compléter dans config/pricing.
  specialDays: { "12-24": 1.3, "12-31": 1.3, "01-01": 1.2 },
};
const inCI = (p) => p && p.lat > 4 && p.lat < 11 && p.lng > -9 && p.lng < -2;
const fr = (x) => String(Math.round(x * 100) / 100).replace(".", ",");

export default function mountPricing(app, { admin, db }) {
  const fail = (code, msg) => Object.assign(new Error(msg), { httpCode: code });

  // ── Réglages (document config/pricing, relu toutes les 5 min) ──
  let cfg = BASE_CFG, cfgAt = 0;
  async function config() {
    if (Date.now() - cfgAt < 300000) return cfg;
    cfgAt = Date.now();
    try {
      const s = await db.collection("config").doc("pricing").get();
      const o = s.exists ? s.data() : {};
      cfg = { ...BASE_CFG, ...o, specialDays: { ...BASE_CFG.specialDays, ...(o.specialDays || {}) } };
    } catch (e) { console.error("pricing: config", e.message); }
    return cfg;
  }

  // ── Horaires (Abidjan = UTC) ──
  function timeFactor(c, now) {
    const d = new Date(now), h = d.getUTCHours() + d.getUTCMinutes() / 60, wd = d.getUTCDay(); // 0 = dimanche
    const week = wd >= 1 && wd <= 5;
    if (week && ((h >= 6.5 && h < 9.5) || (h >= 16.5 && h < 20.5))) return { f: c.peak, why: "Heure de pointe" };
    const weekendNight = ((wd === 5 || wd === 6) && h >= 22) || ((wd === 6 || wd === 0) && h < 5);
    if (weekendNight) return { f: c.weekendNight, why: "Nuit du week-end" };
    if (h >= 22 || h < 5) return { f: c.night, why: "Nuit" };
    return { f: 1, why: "" };
  }
  function specialFactor(c, now) {
    // La soirée d'un jour spécial compte jusqu'à 5 h le lendemain.
    const t = new Date(now - (new Date(now).getUTCHours() < 5 ? 86400000 : 0));
    const iso = t.toISOString().slice(0, 10), md = iso.slice(5);
    const f = Number(c.specialDays[iso] || c.specialDays[md] || 1);
    return f > 1 ? { f, why: "Jour spécial" } : { f: 1, why: "" };
  }

  // ── Demande autour du client (rayon 4 km), lissée : +0,1 au plus toutes les 5 min ──
  const demandCache = new Map(), smooth = new Map();
  async function demandFactor(c, p, now) {
    const cell = `${p.lat.toFixed(2)},${p.lng.toFixed(2)}`;
    const hit = demandCache.get(cell);
    if (hit && now - hit.at < 60000) return hit.v;
    let pending = 0, free = 0;
    try {
      const [bs, ds] = await Promise.all([
        db.collection("bookings").where("status", "==", "pending").limit(300).get(),
        db.collection("drivers").where("isOnline", "==", true).limit(400).get(),
      ]);
      const since = now - c.demandWindowMin * 60000;
      bs.forEach((d) => {
        const b = d.data(), q = ll(b.pickupLocation);
        const at = b.createdAt && b.createdAt.toMillis ? b.createdAt.toMillis() : now;
        if (q && at >= since && haversine(p, q) <= c.demandRadiusM) pending++;
      });
      ds.forEach((d) => {
        const x = d.data(), q = ll(x.location);
        if (q && (x.status || "available") === "available" && haversine(p, q) <= c.demandRadiusM) free++;
      });
    } catch (e) { console.error("pricing: demande", e.message); }
    const r = pending / Math.max(1, free);
    const target = r <= 1 ? 1 : r <= 1.5 ? 1.1 : r <= 2 ? 1.2 : r <= 3 ? 1.35 : 1.5;
    const prev = smooth.get(cell);
    let m = target;
    if (prev && target > prev.m) m = now - prev.at >= 300000 ? Math.min(target, prev.m + 0.1) : prev.m;
    if (!prev || m !== prev.m) smooth.set(cell, { m, at: now });
    const v = { f: Math.round(m * 100) / 100, pending, free, why: m > 1 ? "Forte demande" : "" };
    demandCache.set(cell, { v, at: now });
    if (demandCache.size > 500) demandCache.clear();
    return v;
  }

  // ── Pluie (Open-Meteo, gratuit, sans clé), mise en cache 15 min ──
  const rainCache = new Map();
  async function rainFactor(c, p, now) {
    const cell = `${p.lat.toFixed(1)},${p.lng.toFixed(1)}`;
    const hit = rainCache.get(cell);
    if (hit && now - hit.at < 900000) return hit.v;
    let v = { f: 1, why: "" };
    try {
      const r = await fetch(`https://api.open-meteo.com/v1/forecast?latitude=${p.lat}&longitude=${p.lng}&current=precipitation`,
        { signal: AbortSignal.timeout(3000) });
      const mm = Number(((await r.json()).current || {}).precipitation || 0);
      if (mm >= c.rainMm) v = { f: c.rain, why: "Pluie" };
    } catch (_) {}
    rainCache.set(cell, { v, at: now });
    return v;
  }

  // ── Trajet avec le trafic (Mapbox), arrêts compris ──
  async function route(pts) {
    if (MAPBOX && pts.length >= 2 && pts.length <= 25) {
      try {
        const r = await fetch("https://api.mapbox.com/directions/v5/mapbox/driving-traffic/" +
          pts.map((p) => `${p.lng},${p.lat}`).join(";") + `?overview=false&access_token=${MAPBOX}`,
          { signal: AbortSignal.timeout(8000) });
        const rt = r.ok ? ((await r.json()).routes || [])[0] : null;
        if (rt) return { km: rt.distance / 1000, min: rt.duration / 60, src: "mapbox" };
      } catch (_) {}
    }
    let m = 0;
    for (let i = 1; i < pts.length; i++) m += haversine(pts[i - 1], pts[i]);
    const km = (m / 1000) * 1.3;
    return { km, min: (km / 20) * 60, src: "estimate" };
  }

  async function tierOf(uid) {
    try {
      const s = await db.collection("loyalty").doc(String(uid)).get();
      return s.exists ? s.data().tier || "silver" : "silver";
    } catch (_) { return "silver"; }
  }

  // ── Devis complet pour toutes les gammes ──
  async function computeQuote(uid, pick, dest, stops = []) {
    const c = await config(), now = Date.now();
    const pts = [pick, ...stops, dest];
    const [rt, dm, rn, tier] = await Promise.all([route(pts), demandFactor(c, pick, now), rainFactor(c, pick, now), tierOf(uid)]);
    const tf = timeFactor(c, now), sp = specialFactor(c, now);
    const loyal = tier === "gold" || tier === "black";
    const cap = loyal ? Math.min(c.loyalCap, c.maxSurge) : c.maxSurge;
    const raw = tf.f * dm.f * rn.f * sp.f;
    const surge = Math.round(Math.min(raw, cap) * 100) / 100;
    const jamMin = Math.max(0, rt.min - (rt.km / c.freeFlowKmh) * 60);
    const longKm = Math.max(0, rt.km - c.longFromKm);
    const nearAirport = [pick, dest].some((p) => haversine(p, c.airport) <= c.airportRadiusM);
    const reasons = [];
    for (const x of [tf, dm, rn, sp]) if (x.f > 1 && x.why) reasons.push(`${x.why} ×${fr(x.f)}`);
    if (jamMin >= 5) reasons.push(`Bouchons +${Math.round(jamMin)} min`);
    if (loyal && raw > cap) reasons.push(`Avantage ${tier === "black" ? "Black" : "Or"} : majoration limitée`);
    if (nearAirport) reasons.push("Aéroport");
    const prices = {};
    for (const k of CLASSES) {
      const mult = multiplierFor(k);
      const base = c.baseFare, distance = rt.km * c.perKm + longKm * c.perKm * c.longExtra;
      const time = rt.min * c.perMinute + jamMin * c.jamPerMinute;
      const sub = (base + distance + time) * mult * surge;
      const minimum = c.minimumFare * mult;
      const total = roundStep(Math.max(sub, minimum) + (nearAirport ? c.airportFee : 0), c.roundTo);
      prices[k] = { total, base, distance: Math.round(distance), time: Math.round(time), mult, surge, minimumApplied: sub < minimum };
    }
    return {
      km: Math.round(rt.km * 10) / 10, min: Math.round(rt.min), jamMin: Math.round(jamMin), src: rt.src,
      surge, reasons, prices, demand: { pending: dm.pending, free: dm.free }, tier,
    };
  }

  const classOf = (vehicleId) => {
    const s = String(vehicleId || "").toLowerCase();
    return CLASSES.find((k) => s.includes(k)) || "berline";
  };

  // ── Client : devis garanti 5 minutes ──
  app.post("/rides/quote", async (req, res) => {
    try {
      const h = req.headers.authorization || "";
      if (!h.startsWith("Bearer ")) throw fail(401, "not_signed_in");
      let uid;
      try { uid = (await admin.auth().verifyIdToken(h.slice(7))).uid; } catch (_) { throw fail(401, "session_expired"); }
      const body = req.body || {};
      const pick = ll(body.pickup), dest = ll(body.destination);
      const stops = (Array.isArray(body.stops) ? body.stops : []).slice(0, 3).map(ll);
      if (!inCI(pick) || !inCI(dest) || stops.some((s) => !inCI(s))) throw fail(400, "bad_points");
      const q = await computeQuote(uid, pick, dest, stops);
      const c = await config(), now = Date.now();
      const ref = db.collection("priceQuotes").doc();
      const totals = Object.fromEntries(Object.entries(q.prices).map(([k, v]) => [k, v.total]));
      await ref.set({ uid, totals, surge: q.surge, reasons: q.reasons, km: q.km, min: q.min, jamMin: q.jamMin,
        createdAt: now, expiresAt: now + c.quoteTtlMin * 60000 });
      res.json({ quoteId: ref.id, expiresAt: now + c.quoteTtlMin * 60000, ...q });
    } catch (e) {
      const code = e.httpCode || 500;
      if (code === 500) console.error("rides/quote:", e);
      res.status(code).json({ error: code === 500 ? "server_error" : e.message });
    }
  });

  // ── Contrôle de chaque nouvelle commande : prix ramené au devis serveur (offre client 90 % à 130 %) ──
  async function checkBooking(ref, b) {
    const c = await config(), now = Date.now();
    const k = classOf(b.vehicleId);
    let quoted = 0, source = "quote";
    if (b.quoteId) {
      const s = await db.collection("priceQuotes").doc(String(b.quoteId)).get().catch(() => null);
      const q = s && s.exists ? s.data() : null;
      if (q && q.uid === b.clientId && now - q.createdAt <= c.acceptQuoteMin * 60000) quoted = Number(q.totals && q.totals[k]) || 0;
    }
    if (!quoted) {
      const pick = ll(b.pickupLocation), dest = ll(b.destinationLocation);
      if (!pick || !dest) return;
      const stops = (Array.isArray(b.stops) ? b.stops : []).map(ll).filter(Boolean);
      quoted = (await computeQuote(b.clientId, pick, dest, stops)).prices[k].total;
      source = "recalcul";
    }
    const asked = Number(b.estimatedPrice) || 0;
    const lo = roundStep(quoted * c.offerMin, c.roundTo), hi = roundStep(quoted * c.offerMax, c.roundTo);
    const price = Math.min(Math.max(asked || quoted, lo), hi);
    await ref.update({ estimatedPrice: price, quotedPrice: quoted, priceChecked: true, priceSource: source });
    if (price !== asked) console.log("pricing", ref.id.slice(0, 6), "prix", asked, "->", price, `(${source} ${quoted})`);
  }
  const busy = new Set();
  db.collection("bookings").where("status", "==", "pending").onSnapshot(
    (snap) => snap.docChanges().forEach((ch) => {
      if (ch.type === "removed") return;
      const b = ch.doc.data();
      if (b.priceChecked || busy.has(ch.doc.id)) return;
      busy.add(ch.doc.id);
      checkBooking(ch.doc.ref, b).catch((e) => console.error("pricing check", ch.doc.id.slice(0, 6), e.message))
        .finally(() => busy.delete(ch.doc.id));
    }),
    (e) => console.error("pricing: écoute", e.message),
  );

  console.log("pricing: actif (prix intelligent premium)");
}

export { BASE_CFG };
