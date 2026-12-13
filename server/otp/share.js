// share.js : partage de course (lien de suivi public, limité et révocable)
import crypto from "crypto";
import fs from "fs";
import path from "path";
import { fileURLToPath } from "url";

const dir = path.dirname(fileURLToPath(import.meta.url));
const ACTIVE = ["accepted", "driver_arriving", "arrived", "waiting", "in_progress", "queued"];
const LABELS = {
  queued: "Le chauffeur est en route", accepted: "Le chauffeur est en route",
  driver_arriving: "Le chauffeur arrive", arrived: "Le chauffeur est arrivé",
  waiting: "En attente du passager", in_progress: "Course en cours",
  completed: "Course terminée", cancelled: "Course annulée", pending: "Recherche d'un chauffeur",
};
const ms = (t) => (t && t.toMillis ? t.toMillis() : 0);
const pt = (v) => {
  if (!v) return null;
  const lat = v.latitude ?? v._latitude, lng = v.longitude ?? v._longitude;
  return typeof lat === "number" && typeof lng === "number" ? { lat, lng } : null;
};
const TOKEN_RE = /^[A-Za-z0-9_-]{20,40}$/;
const ID_RE = /^[A-Za-z0-9]{10,40}$/;
const base = () => (process.env.PUBLIC_BASE_URL || "https://luxora-otp.onrender.com").replace(/\/+$/, "");

export default function mountShare(app, { admin, db }) {
  const FV = admin.firestore.FieldValue;
  const uidOf = async (req) => {
    const m = /^Bearer (.+)$/.exec(req.headers.authorization || "");
    if (!m) return null;
    try { return (await admin.auth().verifyIdToken(m[1])).uid; } catch { return null; }
  };
  const bad = (res, code, message) => res.status(code).json({ error: code === 401 ? "not_signed_in" : "refused", message });

  app.post("/rides/share", async (req, res) => {
    try {
      const uid = await uidOf(req);
      if (!uid) return bad(res, 401, "Session expirée.");
      const bookingId = String((req.body && req.body.bookingId) || "");
      if (!ID_RE.test(bookingId)) return bad(res, 400, "Course invalide.");
      const bref = db.collection("bookings").doc(bookingId);
      const b = (await bref.get()).data();
      if (!b || b.clientId !== uid) return bad(res, 404, "Course introuvable.");
      if (!ACTIVE.includes(b.status)) return bad(res, 409, "Cette course n'est pas en cours.");
      let token = b.shareToken;
      if (token) {
        const s = await db.collection("shares").doc(token).get();
        if (!s.exists || s.data().revoked) token = null;
      }
      if (!token) {
        token = crypto.randomBytes(18).toString("base64url");
        await db.collection("shares").doc(token).set({ bookingId, clientId: uid, createdAt: FV.serverTimestamp(), revoked: false });
        await bref.update({ shareToken: token });
      }
      res.json({ url: base() + "/t/" + token });
    } catch (e) {
      console.error("rides/share", e.message);
      res.status(500).json({ error: "server", message: "Impossible de créer le lien." });
    }
  });

  app.post("/rides/share/stop", async (req, res) => {
    try {
      const uid = await uidOf(req);
      if (!uid) return bad(res, 401, "Session expirée.");
      const bookingId = String((req.body && req.body.bookingId) || "");
      if (!ID_RE.test(bookingId)) return bad(res, 400, "Course invalide.");
      const b = (await db.collection("bookings").doc(bookingId).get()).data();
      if (!b || b.clientId !== uid) return bad(res, 404, "Course introuvable.");
      if (b.shareToken) await db.collection("shares").doc(b.shareToken).update({ revoked: true }).catch(() => {});
      res.json({ ok: true });
    } catch (e) {
      console.error("rides/share/stop", e.message);
      res.status(500).json({ error: "server", message: "Impossible d'arrêter le partage." });
    }
  });

  app.get("/t/:token", (_req, res) => {
    res.set({ "Cache-Control": "no-store", "X-Frame-Options": "DENY", "Referrer-Policy": "no-referrer" })
      .type("html").send(fs.readFileSync(path.join(dir, "share.html"), "utf8"));
  });

  app.get("/t/:token/data", async (req, res) => {
    res.set("Cache-Control", "no-store");
    try {
      const token = String(req.params.token || "");
      if (!TOKEN_RE.test(token)) return res.status(404).json({ error: "Lien invalide." });
      const s = await db.collection("shares").doc(token).get();
      if (!s.exists) return res.status(404).json({ error: "Lien invalide." });
      if (s.data().revoked) return res.status(410).json({ error: "Le partage a été arrêté." });
      const b = (await db.collection("bookings").doc(s.data().bookingId).get()).data();
      if (!b) return res.status(404).json({ error: "Course introuvable." });
      const ended = b.status === "completed" || b.status === "cancelled";
      const endAt = Math.max(ms(b.completedAt), ms(b.cancelledAt), ms(b.updatedAt));
      if (ended && endAt && Date.now() - endAt > 30 * 60000) return res.status(410).json({ error: "Ce lien a expiré." });
      const hasDriver = !!b.driverId && b.status !== "pending";
      res.json({
        label: LABELS[b.status] || "Course en cours",
        ended,
        destination: b.destinationAddress || b.destination || "",
        driver: hasDriver ? {
          firstName: String(b.driverName || "").trim().split(/\s+/)[0] || "",
          vehicle: [b.driverBrand, b.driverVehicle, b.driverColor].filter(Boolean).join(" "),
          plate: b.driverPlate || "",
        } : null,
        driverPoint: hasDriver && !ended ? pt(b.driverLocation) : null,
        driverAt: hasDriver ? ms(b.driverLocationUpdatedAt) || null : null,
        pickupPoint: pt(b.pickupLocation),
        destPoint: pt(b.destinationLocation),
      });
    } catch (e) {
      console.error("share data", e.message);
      res.status(500).json({ error: "Erreur serveur." });
    }
  });
}
