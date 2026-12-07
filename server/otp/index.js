import express from "express";
import crypto from "crypto";
import admin from "firebase-admin";
import rateLimit from "express-rate-limit";

const {
  FIREBASE_SERVICE_ACCOUNT, OTP_SECRET, WA_TOKEN, WA_PHONE_NUMBER_ID,
  WA_TEMPLATE = "luxora_otp", WA_LANG = "fr", GRAPH_VERSION = "v21.0",
  OTP_DRY_RUN = "false", REQUIRE_APPCHECK = "false", PORT = "3000",
  WA_BUTTON = "true",
} = process.env;

if (!FIREBASE_SERVICE_ACCOUNT || !OTP_SECRET) {
  console.error("Variables manquantes : FIREBASE_SERVICE_ACCOUNT, OTP_SECRET");
  process.exit(1);
}

if (OTP_DRY_RUN !== "true" && (!WA_TOKEN || !WA_PHONE_NUMBER_ID)) {
  console.error("Mode reel : WA_TOKEN et WA_PHONE_NUMBER_ID requis (ou OTP_DRY_RUN=true)");
  process.exit(1);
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
const hash = (phone, code) =>
  crypto.createHmac("sha256", OTP_SECRET).update(`${phone}:${code}`).digest("hex");
const docFor = (phone) =>
  db.collection("otp_requests").doc(crypto.createHash("sha256").update(phone).digest("hex"));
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
  if (OTP_DRY_RUN === "true") {
    console.log(`[DRY RUN] code pour ${phone} : ${code}`);
    return;
  }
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

app.get("/", (_req, res) => res.send("ok"));

app.post("/otp/request", checkAppCheck, h(async (req, res) => {
  const phone = String(req.body?.phone || "").trim();
  if (!E164.test(phone)) return res.status(400).json({ error: "invalid_phone" });

  const ref = docFor(phone);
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
    await sendWhatsApp(phone, code);
  } catch (e) {
    console.error(e.message);
    return res.status(502).json({ error: "send_failed" });
  }
  await ref.set({
    codeHash: hash(phone, code),
    expiresAt: now + 300_000,
    attempts: 0,
    lastSentAt: now,
    windowStart,
    sentCount: sentCount + 1,
  });
  res.json({ ok: true });
}));

app.post("/otp/verify", checkAppCheck, h(async (req, res) => {
  const phone = String(req.body?.phone || "").trim();
  const code = String(req.body?.code || "").trim();
  if (!E164.test(phone) || !/^\d{6}$/.test(code)) {
    return res.status(400).json({ error: "invalid_input" });
  }
  const ref = docFor(phone);
  const d = (await ref.get()).data();
  if (!d || !d.codeHash || Date.now() > d.expiresAt) {
    return res.status(400).json({ error: "expired" });
  }
  if (d.attempts >= 5) {
    await ref.update({ codeHash: null, expiresAt: 0 });
    return res.status(429).json({ error: "too_many_attempts" });
  }
  const ok = crypto.timingSafeEqual(
    Buffer.from(hash(phone, code)), Buffer.from(d.codeHash));
  if (!ok) {
    await ref.update({ attempts: admin.firestore.FieldValue.increment(1) });
    return res.status(400).json({ error: "wrong_code" });
  }
  await ref.update({ codeHash: null, expiresAt: 0 }); // usage unique

  let user, isNewUser = false;
  try {
    user = await admin.auth().getUserByPhoneNumber(phone);
  } catch (e) {
    if (e.code !== "auth/user-not-found") throw e;
    user = await admin.auth().createUser({ phoneNumber: phone });
    isNewUser = true;
  }
  const token = await admin.auth().createCustomToken(user.uid);
  res.json({ token, isNewUser });
}));

app.listen(Number(PORT), () => console.log(`OTP server sur :${PORT}`));
