// Péages : liste dans tolls.json, détection sur itinéraire et sur trajet réel.
import { readFileSync } from "node:fs";

const RADIUS = 80;       // mètres autour du guichet
const MAX_GAP = 1500;    // au-delà, trou GPS : on ne devine pas
const AGAIN_MS = 300000; // même guichet recompté après 5 minutes

const list = JSON.parse(readFileSync(new URL("./tolls.json", import.meta.url), "utf8"))
  .filter((t) => typeof t.lat === "number" && typeof t.lng === "number" && t.car > 0 && t.big > 0);

const priceOf = (t, vehicleId) => (/suv|van/i.test(String(vehicleId || "")) ? t.big : t.car);

export function distToSegment(p, a, b) {
  const kx = 111320 * Math.cos((p.lat * Math.PI) / 180), ky = 110540;
  const ax = (a.lng - p.lng) * kx, ay = (a.lat - p.lat) * ky;
  const dx = (b.lng - a.lng) * kx, dy = (b.lat - a.lat) * ky;
  const len = dx * dx + dy * dy;
  const u = len ? Math.max(0, Math.min(1, -(ax * dx + ay * dy) / len)) : 0;
  return Math.hypot(ax + u * dx, ay + u * dy);
}

export function tollsOnPath(path, vehicleId) {
  const found = [];
  for (const t of list) {
    let inside = false;
    for (let i = 1; i < path.length; i++) {
      const near = distToSegment(t, path[i - 1], path[i]) <= RADIUS;
      if (near && !inside) found.push({ id: t.id, name: t.name, price: priceOf(t, vehicleId) });
      inside = near;
    }
  }
  return found;
}

export const tollCostOf = (b) => (b.tollsPassed || []).reduce((s, x) => s + (Number(x.price) || 0), 0);

export function mountTolls(app, { admin, db, token }) {
  app.post("/tolls/quote", async (req, res) => {
    try {
      const h = req.headers.authorization || "";
      if (!h.startsWith("Bearer ")) return res.status(401).json({ error: "not_signed_in" });
      try { await admin.auth().verifyIdToken(h.slice(7)); }
      catch (_) { return res.status(401).json({ error: "session_expired" }); }
      const { pickup: a, destination: b, vehicleId } = req.body || {};
      if (![a?.lat, a?.lng, b?.lat, b?.lng].every(Number.isFinite)) {
        return res.status(400).json({ error: "bad_points" });
      }
      const r = await fetch("https://api.mapbox.com/directions/v5/mapbox/driving-traffic/" +
        `${a.lng},${a.lat};${b.lng},${b.lat}?geometries=geojson&overview=full&access_token=${token}`);
      const route = r.ok ? ((await r.json()).routes || [])[0] : null;
      if (!route) return res.status(502).json({ error: "no_route" });
      const tolls = tollsOnPath(route.geometry.coordinates.map(([lng, lat]) => ({ lat, lng })), vehicleId);
      res.json({ tolls, total: tolls.reduce((s, t) => s + t.price, 0) });
    } catch (e) {
      console.error("tolls/quote:", e.message);
      res.status(500).json({ error: "server_error" });
    }
  });

  // Suit les courses en cours et note les guichets réellement franchis.
  const last = new Map();
  db.collection("bookings").where("status", "==", "in_progress").onSnapshot((snap) => {
    for (const ch of snap.docChanges()) {
      const id = ch.doc.id;
      if (ch.type === "removed") { last.delete(id); continue; }
      const b = ch.doc.data(), v = b.driverLocation;
      if (!v) continue;
      const cur = { lat: v.latitude ?? v.lat, lng: v.longitude ?? v.lng };
      const prev = last.get(id);
      last.set(id, cur);
      if (!prev || distToSegment(prev, cur, cur) > MAX_GAP) continue;
      const passed = b.tollsPassed || [];
      const now = Date.now();
      const add = tollsOnPath([prev, cur], b.vehicleId)
        .filter((t) => !passed.some((x) => x.id === t.id && now - x.at < AGAIN_MS))
        .map((t) => ({ ...t, at: now }));
      if (add.length) {
        ch.doc.ref.update({ tollsPassed: admin.firestore.FieldValue.arrayUnion(...add) })
          .catch((e) => console.error("tolls:", e.message));
      }
    }
  }, (e) => console.error("tolls watch:", e.message));
}
