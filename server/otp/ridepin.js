// ridepin.js : code de départ à 4 chiffres.
// Le client reçoit le code dans son app ; le chauffeur ne peut démarrer la course
// qu'en le saisissant (5 essais, puis blocage 10 minutes). Le code est stocké dans
// bookingSecrets/{bookingId}, illisible par les apps (règles : tout refusé).
// Coupure d'urgence : RIDE_PIN=0 (le chauffeur démarre alors sans code, via le serveur).
import crypto from "crypto";

const START_FROM = ["driver_arriving", "arrived", "waiting"];
const MAX_TRIES = 5;
const LOCK_MS = 10 * 60 * 1000;

export default function mountRidePin(app, { admin, db, wa }) {
  const FV = admin.firestore.FieldValue;
  const ON = process.env.RIDE_PIN !== "0";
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
  const secretRef = (id) => db.collection("bookingSecrets").doc(id);

  // Envoi du code au passager (course pour un proche) par modèle WhatsApp.
  const WA_TEMPLATE = process.env.WA_PIN_TEMPLATE || "luxora_code_depart";
  async function sendPinWa(ref, b, pin) {
    if (!wa || !wa.token || !wa.phoneId) return { ok: false, reason: "wa_off" };
    const to = String(b.passengerPhone || "").replace(/\D/g, "");
    if (!b.forOther || to.length < 12) return { ok: false, reason: "no_passenger" };
    const driver = [b.driverName, b.driverPlate].filter(Boolean).join(" · ") || "Luxora";
    try {
      const r = await fetch(`https://graph.facebook.com/${wa.version}/${wa.phoneId}/messages`, {
        method: "POST",
        headers: { Authorization: `Bearer ${wa.token}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          messaging_product: "whatsapp",
          to,
          type: "template",
          template: {
            name: WA_TEMPLATE,
            language: { code: process.env.WA_PIN_LANG || wa.lang || "fr" },
            components: [{
              type: "body",
              parameters: [
                { type: "text", text: String(b.passengerName || "").slice(0, 40) || "Bonjour" },
                { type: "text", text: driver.slice(0, 60) },
                { type: "text", text: String(pin) },
              ],
            }],
          },
        }),
      });
      if (!r.ok) {
        console.error("ridepin: WhatsApp refusé", r.status, (await r.text()).slice(0, 300));
        return { ok: false, reason: "wa_error" };
      }
      await secretRef(ref.id).set({ waSentAt: FV.serverTimestamp() }, { merge: true });
      console.log("ridepin: code envoyé par WhatsApp", ref.id.slice(0, 6));
      return { ok: true };
    } catch (e) {
      console.error("ridepin: WhatsApp", e.message);
      return { ok: false, reason: "wa_error" };
    }
  }

  // Client : son code de départ (créé au premier appel).
  app.post("/rides/pin", wrap("rides/pin", async (req, res) => {
    const uid = await uidOf(req);
    const ref = bookingRef((req.body || {}).bookingId);
    const snap = await ref.get();
    if (!snap.exists) throw fail(404, "not_found");
    const b = snap.data();
    if (b.clientId !== uid) throw fail(403, "not_your_ride");
    if (["completed", "cancelled"].includes(b.status)) throw fail(409, "closed");
    const pin = await db.runTransaction(async (tx) => {
      const s = await tx.get(secretRef(ref.id));
      if (s.exists && s.data().pin) return s.data().pin;
      const p = String(crypto.randomInt(0, 10000)).padStart(4, "0");
      tx.set(secretRef(ref.id), { pin: p, clientId: uid, attempts: 0, createdAt: FV.serverTimestamp() });
      return p;
    });
    // Course pour un proche : envoi automatique au passager dès qu'un chauffeur est attribué.
    let waSent = false;
    if (b.forOther && b.driverId) {
      const s = (await secretRef(ref.id).get()).data() || {};
      waSent = !!s.waSentAt || (await sendPinWa(ref, b, pin)).ok;
    }
    res.json({ pin, required: ON, started: b.status === "in_progress", waSent });
  }));

  // Chauffeur : démarrage de la course avec le code donné par le client.
  app.post("/rides/start", wrap("rides/start", async (req, res) => {
    const uid = await uidOf(req);
    const body = req.body || {};
    const ref = bookingRef(body.bookingId);
    const pin = String(body.pin || "").replace(/\D/g, "");
    const out = await db.runTransaction(async (tx) => {
      const [bs, ss] = await Promise.all([tx.get(ref), tx.get(secretRef(ref.id))]);
      const b = bs.data();
      if (!b) return { err: [404, "not_found"] };
      if (b.driverId !== uid) return { err: [403, "not_your_ride"] };
      if (b.status === "in_progress") return { already: true };
      if (!START_FROM.includes(b.status)) return { err: [409, "not_arrived"] };
      const now = Date.now();
      let verified = false;
      if (ON && ss.exists) {
        const s = ss.data();
        if ((s.lockedUntil || 0) > now) {
          return { err: [429, "pin_locked"], wait: Math.ceil((s.lockedUntil - now) / 60000) };
        }
        if (pin !== s.pin) {
          const attempts = (s.attempts || 0) + 1;
          tx.update(secretRef(ref.id), attempts >= MAX_TRIES
            ? { attempts: 0, lockedUntil: now + LOCK_MS }
            : { attempts });
          return attempts >= MAX_TRIES
            ? { err: [429, "pin_locked"], wait: LOCK_MS / 60000 }
            : { err: [403, "bad_pin"], left: MAX_TRIES - attempts };
        }
        verified = true;
        tx.update(secretRef(ref.id), { attempts: 0, usedAt: FV.serverTimestamp() });
      }
      tx.update(ref, {
        status: "in_progress",
        startedAt: FV.serverTimestamp(),
        waitingEndedAt: FV.serverTimestamp(),
        pinVerified: verified,
        updatedAt: FV.serverTimestamp(),
      });
      return { verified, skipped: ON && !ss.exists };
    });
    if (out.err) {
      return res.status(out.err[0]).json({ error: out.err[1], left: out.left, wait: out.wait });
    }
    if (out.skipped) console.log("ridepin: démarrage sans code (client sans code)", ref.id.slice(0, 6));
    res.json({ ok: true, ...out });
  }));

  // Client : renvoyer le code au passager par WhatsApp (au plus une fois toutes les 2 minutes).
  app.post("/rides/pin/whatsapp", wrap("rides/pin/whatsapp", async (req, res) => {
    const uid = await uidOf(req);
    const ref = bookingRef((req.body || {}).bookingId);
    const snap = await ref.get();
    if (!snap.exists) throw fail(404, "not_found");
    const b = snap.data();
    if (b.clientId !== uid) throw fail(403, "not_your_ride");
    if (["completed", "cancelled", "in_progress"].includes(b.status)) throw fail(409, "closed");
    const s = (await secretRef(ref.id).get()).data();
    if (!s || !s.pin) throw fail(409, "no_pin");
    const last = s.waSentAt && s.waSentAt.toMillis ? s.waSentAt.toMillis() : 0;
    if (Date.now() - last < 120000) throw fail(429, "too_soon");
    const r = await sendPinWa(ref, b, s.pin);
    if (!r.ok) throw fail(502, r.reason);
    res.json({ ok: true });
  }));

  console.log("ridepin:", ON ? "actif" : "désactivé (RIDE_PIN=0)");
}
