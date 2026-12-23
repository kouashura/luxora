import mountContactCopy from "./contactcopy.js";
import mountPush from "./push.js";
import mountHealth from "./health.js";
import express from "express";
import crypto from "crypto";
import admin from "firebase-admin";
import rateLimit from "express-rate-limit";
import mountWallet from "./wallet.js";
import mountRidePay from "./ridepay.js";
import mountAgent from "./agent.js";
import { mountSos } from "./sos.js";
import mountRideGuard from "./rideGuard.js";
import mountAgentKyc from "./agentkyc.js";
import mountWavePages from "./wavepages.js";
import mountRides from "./rides.js";
import mountPricing from "./pricing.js";
import mountLoyalty from "./loyalty.js";
import mountStops from "./stops.js";
import mountRidePin from "./ridepin.js";
import mountDispatch from "./dispatch.js";
import mountShare from "./share.js";

const {
  FIREBASE_SERVICE_ACCOUNT, OTP_SECRET,
  WA_TOKEN, WA_PHONE_NUMBER_ID,
  WA_TEMPLATE = "luxora_otp", WA_LANG = "fr", GRAPH_VERSION = "v25.0",
  WA_BUTTON = "true", WHATSAPP_ENABLED = "false",
  RESEND_API_KEY, MAIL_FROM = "Luxora <no-reply@mail.shurahr.com>",
  OTP_DRY_RUN = "false", REQUIRE_APPCHECK = "false", PORT = "3000",
} = process.env;

if (!FIREBASE_SERVICE_ACCOUNT || !OTP_SECRET) {
  console.error("Variables manquantes : FIREBASE_SERVICE_ACCOUNT, OTP_SECRET");
  process.exit(1);
}
if (OTP_DRY_RUN !== "true") {
  if (!RESEND_API_KEY) {
    console.error("Mode reel : RESEND_API_KEY requis (ou OTP_DRY_RUN=true)");
    process.exit(1);
  }
  if (WHATSAPP_ENABLED === "true" && (!WA_TOKEN || !WA_PHONE_NUMBER_ID)) {
    console.error("WHATSAPP_ENABLED=true : WA_TOKEN et WA_PHONE_NUMBER_ID requis");
    process.exit(1);
  }
}

admin.initializeApp({
  credential: admin.credential.cert(JSON.parse(FIREBASE_SERVICE_ACCOUNT)),
});
const db = admin.firestore();

const app = express();
app.set("trust proxy", 1);
app.use(express.json({ limit: "2kb" }));
app.use(rateLimit({ windowMs: 60_000, limit: 30 }));

const E164 = /^\+[1-9]\d{7,14}$/;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

// Identifie la demande : canal "email" ou "whatsapp" (par défaut).
function identify(body) {
  if (body?.channel === "email") {
    const email = String(body?.email || "").trim().toLowerCase();
    if (email.length > 254 || !EMAIL.test(email)) return null;
    return { channel: "email", key: `email:${email}`, email };
  }
  const phone = String(body?.phone || "").trim();
  if (!E164.test(phone)) return null;
  return { channel: "whatsapp", key: `phone:${phone}`, phone };
}

const hash = (key, code) =>
  crypto.createHmac("sha256", OTP_SECRET).update(`${key}:${code}`).digest("hex");
const docFor = (key) =>
  db.collection("otp_requests").doc(crypto.createHash("sha256").update(key).digest("hex"));
const h = (fn) => (req, res) =>
  fn(req, res).catch((e) => { console.error(e); res.status(500).json({ error: "server" }); });

async function checkAppCheck(req, res, next) {
  if (REQUIRE_APPCHECK !== "true") return next();
  try {
    await admin.appCheck().verifyToken(req.get("X-Firebase-AppCheck") || "");
    next();
  } catch {
    res.status(401).json({ error: "app_check" });
  }
}

async function sendWhatsApp(phone, code) {
  const r = await fetch(
    `https://graph.facebook.com/${GRAPH_VERSION}/${WA_PHONE_NUMBER_ID}/messages`,
    {
      method: "POST",
      headers: { Authorization: `Bearer ${WA_TOKEN}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        messaging_product: "whatsapp",
        to: phone.slice(1),
        type: "template",
        template: {
          name: WA_TEMPLATE,
          language: { code: WA_LANG },
          components: [
            { type: "body", parameters: [{ type: "text", text: code }] },
            ...(WA_BUTTON === "false" ? [] : [
              { type: "button", sub_type: "url", index: "0", parameters: [{ type: "text", text: code }] },
            ]),
          ],
        },
      }),
    }
  );
  if (!r.ok) {
    let info = "";
    try {
      const j = await r.json();
      info = `${j.error?.code} ${j.error?.message}`;
    } catch {}
    throw new Error(`whatsapp ${r.status} ${info}`);
  }
}

async function sendEmail(to, code) {
  const r = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { Authorization: `Bearer ${RESEND_API_KEY}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      from: MAIL_FROM,
      to: [to],
      subject: `Votre code Luxora : ${code}`,
      text:
        `Votre code de vérification Luxora est ${code}.\n\n` +
        `Il est valable 5 minutes. Si vous n'êtes pas à l'origine de cette demande, ignorez ce message.`,
      html:
        `<div style="font-family:Arial,sans-serif;max-width:420px;margin:auto">` +
        `<p>Votre code de vérification Luxora :</p>` +
        `<p style="font-size:32px;letter-spacing:6px;font-weight:bold">${code}</p>` +
        `<p style="color:#666">Il est valable 5 minutes. Si vous n'êtes pas à l'origine de cette demande, ignorez ce message.</p>` +
        `</div>`,
    }),
  });
  if (!r.ok) {
    let info = "";
    try {
      const j = await r.json();
      info = `${j.name} ${j.message}`;
    } catch {}
    throw new Error(`email ${r.status} ${info}`);
  }
}

async function sendCode(id, code) {
  if (OTP_DRY_RUN === "true") {
    console.log(`[DRY RUN] code pour ${id.key} : ${code}`);
    return;
  }
  if (id.channel === "email") return sendEmail(id.email, code);
  return sendWhatsApp(id.phone, code);
}

async function userFor(id) {
  const auth = admin.auth();
  if (id.channel === "email") {
    try {
      return { user: await auth.getUserByEmail(id.email), isNewUser: false };
    } catch (e) {
      if (e.code !== "auth/user-not-found") throw e;
    }
    const user = await auth.createUser({ email: id.email, emailVerified: true });
    return { user, isNewUser: true };
  }
  try {
    return { user: await auth.getUserByPhoneNumber(id.phone), isNewUser: false };
  } catch (e) {
    if (e.code !== "auth/user-not-found") throw e;
  }
  const user = await auth.createUser({ phoneNumber: id.phone });
  return { user, isNewUser: true };
}

app.get("/", (_req, res) => res.send("ok"));

app.post("/otp/request", checkAppCheck, h(async (req, res) => {
  const id = identify(req.body);
  if (!id) return res.status(400).json({ error: id === null && req.body?.channel === "email" ? "invalid_email" : "invalid_phone" });
  if (id.channel === "whatsapp" && OTP_DRY_RUN !== "true" && WHATSAPP_ENABLED !== "true") {
    return res.status(400).json({ error: "channel_disabled" });
  }

  const ref = docFor(id.key);
  const now = Date.now();
  const d = (await ref.get()).data() || {};
  const inWindow = d.windowStart && now - d.windowStart < 3_600_000;
  const windowStart = inWindow ? d.windowStart : now;
  const sentCount = inWindow ? d.sentCount || 0 : 0;

  if (d.lastSentAt && now - d.lastSentAt < 60_000) {
    return res.status(429).json({
      error: "too_soon",
      retryAfter: Math.ceil((60_000 - (now - d.lastSentAt)) / 1000),
    });
  }
  if (sentCount >= 5) return res.status(429).json({ error: "too_many" });

  const code = String(crypto.randomInt(0, 1_000_000)).padStart(6, "0");
  try {
    await sendCode(id, code);
  } catch (e) {
    console.error(e.message);
    return res.status(502).json({ error: "send_failed" });
  }
  await ref.set({
    codeHash: hash(id.key, code),
    expiresAt: now + 300_000,
    attempts: 0,
    lastSentAt: now,
    windowStart,
    sentCount: sentCount + 1,
  });
  res.json({ ok: true });
}));

app.post("/otp/verify", checkAppCheck, h(async (req, res) => {
  const id = identify(req.body);
  const code = String(req.body?.code || "").trim();
  if (!id || !/^\d{6}$/.test(code)) {
    return res.status(400).json({ error: "invalid_input" });
  }
  const ref = docFor(id.key);
  const d = (await ref.get()).data();
  if (!d || !d.codeHash || Date.now() > d.expiresAt) {
    return res.status(400).json({ error: "expired" });
  }
  if (d.attempts >= 5) {
    await ref.update({ codeHash: null, expiresAt: 0 });
    return res.status(429).json({ error: "too_many_attempts" });
  }
  const ok = crypto.timingSafeEqual(
    Buffer.from(hash(id.key, code)), Buffer.from(d.codeHash));
  if (!ok) {
    await ref.update({ attempts: admin.firestore.FieldValue.increment(1) });
    return res.status(400).json({ error: "wrong_code" });
  }
  await ref.update({ codeHash: null, expiresAt: 0 }); // usage unique

  const { user, isNewUser } = await userFor(id);
  const token = await admin.auth().createCustomToken(user.uid);
  res.json({ token, isNewUser });
}));

mountWallet(app, { admin, db });
mountRidePay(app, { admin, db });
mountAgent(app, { admin, db });
mountSos(app, { admin, db, wa: { token: WA_TOKEN, phoneId: WA_PHONE_NUMBER_ID, version: GRAPH_VERSION, lang: WA_LANG } });
mountRideGuard(app, { admin, db });
mountAgentKyc(app, { admin, db });
mountWavePages(app);
mountDispatch(app, { admin, db });
mountHealth(app, { admin, db });
mountContactCopy(app, { admin, db });
mountPush(app, { admin, db });
mountShare(app, { admin, db });
mountLoyalty(app, { admin, db });
mountStops(app, { admin, db });
mountRidePin(app, { admin, db, wa: { token: WA_TOKEN, phoneId: WA_PHONE_NUMBER_ID, version: GRAPH_VERSION, lang: WA_LANG } });
mountRides(app, { admin, db });
mountPricing(app, { admin, db });

app.listen(Number(PORT), () => console.log(`OTP server sur :${PORT}`));
