// Tout ce qui dépend de l'API DigitalPaye est ici.
import { fileURLToPath } from "node:url";
import { randomUUID } from "node:crypto";

const BASE = (process.env.DIGITALPAYE_BASE_URL || "https://api.digitalpaye.com").replace(/\/$/, "");
const PUB = process.env.DIGITALPAYE_PUBLIC_KEY;
const SECRET = process.env.DIGITALPAYE_SECRET;

// Clés envoyées par l'app -> codes DigitalPaye (pays CI).
export const OPERATORS = {
  ORANGE_MONEY_CI: { code: "ORANGE", source: "orangeMoney", label: "Orange Money", needsOtp: true },
  MTN_MONEY_CI: { code: "MTN", source: "mtnMoney", label: "MTN MoMo", needsOtp: false },
  MOOV_MONEY_CI: { code: process.env.DIGITALPAYE_MOOV_CODE || "MOOV", source: "moovMoney", label: "Moov Money", needsOtp: false },
  WAVE_MONEY_CI: { code: process.env.DIGITALPAYE_WAVE_CODE || "WAVE", source: "wave", label: "Wave", needsOtp: false },
};

export async function rawAuth() {
  const basic = Buffer.from(`${PUB}:${SECRET}`).toString("base64");
  const res = await fetch(`${BASE}/v1/auth/token`, {
    method: "POST",
    headers: { Authorization: `Basic ${basic}` },
    signal: AbortSignal.timeout(20000),
  });
  let json = {};
  try { json = await res.json(); } catch {}
  return { status: res.status, json };
}

let cached = null;
async function token() {
  if (cached && cached.exp > Date.now()) return cached.value;
  const { status, json } = await rawAuth();
  const d = json.data || json;
  const value = d.access_token || d.token || null;
  if (status >= 300 || !value) throw new Error("auth_failed");
  // Le jeton vaut 10 minutes : on le renouvelle après 8.
  cached = { value, exp: Date.now() + 8 * 60 * 1000 };
  return value;
}

async function call(method, path, body, extraHeaders = {}) {
  const doCall = async () =>
    fetch(BASE + path, {
      method,
      headers: {
        Authorization: `Bearer ${await token()}`,
        "Content-Type": "application/json",
        ...extraHeaders,
      },
      body: body ? JSON.stringify(body) : undefined,
      signal: AbortSignal.timeout(30000),
    });
  let res = await doCall();
  if (res.status === 401) { cached = null; res = await doCall(); }
  let json = {};
  try { json = await res.json(); } catch {}
  if (!res.ok) {
    const e = new Error("provider_error");
    e.status = res.status;
    e.detail = json.message || json.error || "";
    throw e;
  }
  return json;
}

// Cherche le lien de paiement (https uniquement) dans la réponse de collecte.
function findUrl(o, depth = 0) {
  if (!o || typeof o !== "object" || depth > 3) return null;
  const pref = ["wave_launch_url", "launch_url", "payment_url", "redirect_url", "checkout_url", "urlPayment", "url"];
  for (const k of pref) if (typeof o[k] === "string" && o[k].startsWith("https://")) return o[k];
  for (const v of Object.values(o)) {
    const r = findUrl(v, depth + 1);
    if (r) return r;
  }
  return null;
}

// Code de repli si l'API refuse le premier (versions différentes de l'API).
const ALT_CODES = { WAVE: "WAVE_CI", MOOV: "MOOV_MONEY_CI" };

export async function collect(input) {
  // Wave exige des adresses de retour (pages servies par wavepages.js).
  const base = process.env.PUBLIC_BASE_URL || "https://luxora-otp.onrender.com";
  const payload = /^WAVE/.test(String(input.operator_code || ""))
    ? { success_url: base + "/pay/wave/success", error_url: base + "/pay/wave/error", ...input }
    : input;
  const key = randomUUID(); // même clé si le jeton est renouvelé : pas de double collecte
  let r;
  try {
    r = await call("POST", "/v1/collect", payload, { "Idempotency-Key": key });
  } catch (e) {
    const alt = ALT_CODES[payload.operator_code];
    if (alt && [400, 404, 422].includes(e.status)) {
      console.error("collect:", payload.operator_code, "refusé", e.status, e.detail, "- essai", alt);
      r = await call("POST", "/v1/collect", { ...payload, operator_code: alt }, { "Idempotency-Key": randomUUID() });
    } else {
      throw e;
    }
  }
  const d = r.data || {};
  if (!d.reference) throw new Error("no_reference");
  const st = d.status && typeof d.status === "object" ? d.status.value : d.status;
  if (/^(WAVE|MOOV)/.test(String(payload.operator_code || "")))
    console.log("collect clés de la réponse =", payload.operator_code, Object.keys(d));
  return { reference: d.reference, status: st, url: findUrl(d) };
}

// state : 'paid' | 'failed' | 'pending'
export async function retrieve(reference) {
  const r = await call("GET", `/v1/collects/${encodeURIComponent(reference)}`);
  const d = r.data || {};
  const st = d.status && typeof d.status === "object" ? d.status : { value: d.status };
  const value = String(st.value || "").toLowerCase();
  let state = "pending";
  if (["successful", "success", "completed", "paid"].includes(value)) state = "paid";
  else if (st.is_final === true) state = "failed";
  const amount = d.amounts && d.amounts.charged != null ? d.amounts.charged : d.amount;
  return { state, amount: amount != null ? Number(amount) : null, rawStatus: value };
}

// Tests (sans afficher de secret) :
//   node digitalpaye.js            -> authentification
//   node digitalpaye.js get DPxxxx -> état d'une collecte
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  (async () => {
    if (process.argv[2] === "get") {
      console.log(await retrieve(process.argv[3]));
    } else {
      const { status, json } = await rawAuth();
      const d = json.data && typeof json.data === "object" ? json.data : {};
      console.log("HTTP", status, "| clés :", Object.keys(json), "| clés data :", Object.keys(d));
    }
  })().catch((e) => console.error("Erreur :", e.status || "", e.message, e.detail || ""));
}
