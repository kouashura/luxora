import { mountTolls, tollCostOf } from "./tolls.js";
import { getLoyalty } from "./loyalty.js";

const COMMISSION = Number(process.env.COMMISSION_RATE || 0.15);
const MAPBOX = process.env.MAPBOX_TOKEN || "";

// Barème : miroir de PricingConfig (app client). À modifier ici ET dans l'app.
const P = {
  baseFare: 500, perKm: 150, perMinute: 15, minimumFare: 1000, roundTo: 100,
  maxSurge: 1.8, offerMin: 0.9, offerMax: 1.3,
  freeWait: 3, waitRate: 500, maxWaitBilled: 30,
  freePause: 5, pauseRate: 500, maxPauseMin: 120,
  arrivalTolerance: 150, partialMinShare: 0.25, rounding: 50,
};
const CLASS = { berline: 1.8, suv: 2.3, van: 2.6, limousine: 3.5, prestige: 3.0 };

const multiplierFor = (id) => {
  const s = String(id || "").toLowerCase();
  for (const [k, v] of Object.entries(CLASS)) if (s.includes(k)) return v;
  return 1.8;
};
const roundStep = (v, step) => Math.round(v / step) * step;
const ms = (t) => (t && typeof t.toMillis === "function" ? t.toMillis() : null);
const ll = (v) => {
  if (!v) return null;
  const lat = v.latitude ?? v.lat;
  const lng = v.longitude ?? v.lng ?? v.lon;
  return typeof lat === "number" && typeof lng === "number" ? { lat, lng } : null;
};

function haversine(a, b) {
  const R = 6371000, rad = Math.PI / 180;
  const dLat = (b.lat - a.lat) * rad, dLng = (b.lng - a.lng) * rad;
  const x = Math.sin(dLat / 2) ** 2 +
    Math.cos(a.lat * rad) * Math.cos(b.lat * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(x));
}

function quote(km, min, mult, surge) {
  const sub = (P.baseFare + km * P.perKm + min * P.perMinute) * mult * surge;
  return roundStep(Math.max(sub, P.minimumFare * mult), P.roundTo);
}

// Distance de référence calculée par le serveur (jamais celle du client).
async function refRoute(a, b) {
  if (MAPBOX) {
    try {
      const url = "https://api.mapbox.com/directions/v5/mapbox/driving-traffic/" +
        `${a.lng},${a.lat};${b.lng},${b.lat}?overview=false&access_token=${MAPBOX}`;
      const r = await fetch(url);
      if (r.ok) {
        const rt = ((await r.json()).routes || [])[0];
        if (rt) return { km: rt.distance / 1000, min: rt.duration / 60, src: "mapbox" };
      }
    } catch (_) {}
  }
  const km = (haversine(a, b) / 1000) * 1.3;
  return { km, min: (km / 20) * 60, src: "estimate" };
}

function partialFare(fullPrice, plannedKm, remainingM, traveledM) {
  if (plannedKm < 0.2 || fullPrice <= 0) return null;
  if (remainingM <= P.arrivalTolerance) return null;
  const plannedM = plannedKm * 1000;
  const progressM = Math.min(Math.max(plannedM - remainingM, 0), plannedM);
  const billedM = traveledM > 0 ? Math.min(traveledM, progressM) : progressM;
  const share = Math.min(Math.max(billedM / plannedM, P.partialMinShare), 1);
  const rounded = Math.round((fullPrice * share) / P.rounding) * P.rounding;
  return { price: Math.min(fullPrice, rounded), billedM };
}

function waitingOf(b, now, freeWait = P.freeWait) {
  const ws = ms(b.waitingStartedAt);
  if (ws == null) return { minutes: 0, cost: 0 };
  const we = ms(b.waitingEndedAt) ?? now;
  const minutes = Math.max(0, Math.floor((Math.max(we, ws) - ws) / 60000));
  const billed = Math.min(Math.max(0, minutes - freeWait), P.maxWaitBilled);
  return { minutes, cost: billed * P.waitRate };
}

function pauseOf(b, now) {
  let sec = Number(b.pauseSeconds) || 0;
  const pa = ms(b.pausedAt);
  if (pa != null && now > pa) sec += Math.floor((now - pa) / 1000);
  sec = Math.min(sec, P.maxPauseMin * 60);
  const over = sec - P.freePause * 60;
  return { seconds: sec, cost: over <= 0 ? 0 : Math.ceil(over / 60) * P.pauseRate };
}

export default function mountRides(app, { admin, db }) {
  const FV = admin.firestore.FieldValue;
  const fail = (code, msg) => Object.assign(new Error(msg), { httpCode: code });

  mountTolls(app, { admin, db, token: MAPBOX });

  app.post("/rides/complete", async (req, res) => {
    try {
      const h = req.headers.authorization || "";
      if (!h.startsWith("Bearer ")) throw fail(401, "not_signed_in");
      let uid;
      try { uid = (await admin.auth().verifyIdToken(h.slice(7))).uid; }
      catch (_) { throw fail(401, "session_expired"); }

      const id = String((req.body || {}).bookingId || "");
      if (!id || id.includes("/")) throw fail(400, "bad_booking");
      const bRef = db.collection("bookings").doc(id);
      const pre = await bRef.get();
      if (!pre.exists) throw fail(404, "not_found");
      const p = pre.data();
      if (p.driverId !== uid) throw fail(403, "not_your_ride");

      // Appel réseau HORS transaction (une transaction peut être rejouée).
      const pickup = ll(p.pickupLocation), dest0 = ll(p.destinationLocation);
      const ref = pickup && dest0 ? await refRoute(pickup, dest0) : null;

      const out = await db.runTransaction(async (tx) => {
        const bs = await tx.get(bRef);
        if (!bs.exists) throw fail(404, "not_found");
        const b = bs.data();
        if (b.driverId !== uid) throw fail(403, "not_your_ride");
        if (b.status === "completed") {
          return { duplicate: true, finalPrice: b.finalPrice, commissionAmount: b.commissionAmount,
            endedEarly: !!b.endedEarly };
        }
        if (b.status !== "in_progress") throw fail(409, "not_in_progress");
        const dRef = db.collection("drivers").doc(uid);
        const ds = await tx.get(dRef);
        if (!ds.exists) throw fail(404, "driver_not_found");
        // Commission selon le niveau du chauffeur (Bronze 15 %, Argent 14 %, Or 13 %, Platine 12 %).
        const scs = await tx.get(db.collection("driverScores").doc(uid));
        const lvRate = Number(scs.exists ? scs.data().commissionRate : NaN);
        const rate = lvRate >= 0.05 && lvRate < COMMISSION ? lvRate : COMMISSION;
        // Clients Gold et Black : 5 minutes d'attente offertes (3 pour Silver).
        const lt = b.clientId ? await tx.get(db.collection("loyalty").doc(String(b.clientId))) : null;
        const tierNow = lt && lt.exists ? lt.data().tier : "silver";
        const freeWait = tierNow === "gold" || tierNow === "black" ? 5 : P.freeWait;

        const now = Date.now();
        let price = Number(b.estimatedPrice) || 0;
        if (price <= 0) throw fail(422, "no_price");

        // 1) Prix annoncé : ramené dans la fourchette calculée par le serveur.
        let adjusted = false;
        if (ref) {
          const mult = multiplierFor(b.vehicleId);
          const lo = Math.floor(roundStep(quote(ref.km, ref.min, mult, 1.0) * P.offerMin, P.roundTo) * 0.85);
          const hi = Math.ceil(roundStep(quote(ref.km, ref.min, mult, P.maxSurge) * P.offerMax, P.roundTo) * 1.15);
          const c = Math.min(Math.max(price, lo), hi);
          if (c !== price) { price = c; adjusted = true; }
        }

        // 2) Course arrêtée avant la destination : décidé d'après la position serveur.
        const fullPrice = price;
        let endedEarly = false, billedM = 0;
        const dest = ll(b.destinationLocation), dl = ll(b.driverLocation);
        const dlAt = ms(b.driverLocationUpdatedAt);
        if (ref && dest && dl && dlAt && now - dlAt <= 180000) {
          const pf = partialFare(price, ref.km, haversine(dl, dest) * 1.2, Number(b.traveledMeters) || 0);
          if (pf) { price = pf.price; billedM = pf.billedM; endedEarly = true; }
        }

        // 3) Attente et pause avec le barème du serveur.
        const w = waitingOf(b, now, freeWait), ps = pauseOf(b, now);
        const tollCost = tollCostOf(b);
        const finalPrice = price + w.cost + ps.cost + tollCost;
        // Pas de commission sur le péage : le chauffeur l'a payé au guichet.
        const commission = Math.round((finalPrice - tollCost) * rate);

        const balance = Number(ds.data().walletBalance) || 0;
        const newBalance = balance - commission;

        tx.update(bRef, {
          status: "completed", completedAt: FV.serverTimestamp(),
          waitingMinutes: w.minutes, waitingCost: w.cost,
          pauseSeconds: ps.seconds, pauseCost: ps.cost, pausedAt: FV.delete(),
          finalPrice, commissionAmount: commission, commissionRate: rate,
          tollCost, serverPriced: true, priceAdjusted: adjusted, pricingVersion: 2,
          ...(endedEarly ? { endedEarly: true, fullPrice, billedDistanceM: Math.round(billedM) } : {}),
          updatedAt: FV.serverTimestamp(),
        });
        if (commission > 0) {
          tx.update(dRef, { walletBalance: newBalance, lastWalletUpdate: FV.serverTimestamp() });
          tx.set(dRef.collection("walletTransactions").doc(), {
            type: "debit", amount: commission, source: "commission",
            description: "Commission LUXORA", balanceAfter: newBalance,
            bookingId: id, createdAt: FV.serverTimestamp(),
          });
        }
        return { duplicate: false, finalPrice, commissionAmount: commission, endedEarly };
      });
      res.json(out);
      getLoyalty(admin, db).awardRide(id);
    } catch (e) {
      const code = e.httpCode || 500;
      if (code === 500) console.error("rides/complete:", e);
      res.status(code).json({ error: code === 500 ? "server_error" : e.message });
    }
  });
}
