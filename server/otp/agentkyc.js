// agentkyc.js : validation (KYC) des chauffeurs par les agents
import path from "path";

const CLASSES = ["berline", "suv", "van", "limousine", "prestige"];
const ID_RE = /^[A-Za-z0-9]{10,40}$/;

export default function mountAgentKyc(app, { admin, db }) {
  const FV = admin.firestore.FieldValue;
  const fail = (code, msg) => Object.assign(new Error(msg), { httpCode: code });
  const wrap = (fn) => async (req, res) => {
    try { await fn(req, res); }
    catch (e) {
      const code = e && e.httpCode ? e.httpCode : 500;
      if (code === 500) console.error("agent/kyc:", e);
      res.status(code).json({ error: code === 500 ? "Erreur serveur." : e.message });
    }
  };
  const auth = async (req, res, next) => {
    try {
      const h = req.headers.authorization || "";
      if (!h.startsWith("Bearer ")) return res.status(401).json({ error: "Non connecté." });
      const dec = await admin.auth().verifyIdToken(h.slice(7));
      const snap = await db.collection("agents").doc(dec.uid).get();
      if (!snap.exists || snap.data().active !== true)
        return res.status(403).json({ error: "Accès refusé." });
      req.agent = { uid: dec.uid, name: snap.data().name || dec.email || dec.uid };
      next();
    } catch (_) { res.status(401).json({ error: "Session expirée." }); }
  };

  let bucketCache = null;
  async function getBucket() {
    if (bucketCache) return bucketCache;
    const names = [process.env.FIREBASE_STORAGE_BUCKET,
      "luxora-2d672.firebasestorage.app", "luxora-2d672.appspot.com"].filter(Boolean);
    for (const n of names) {
      try {
        const b = admin.storage().bucket(n);
        await b.getFiles({ maxResults: 1 });
        bucketCache = b;
        return b;
      } catch (e) { console.error("agent/kyc bucket", n, "->", e.message); }
    }
    throw fail(500, "Stockage des documents introuvable.");
  }

  const card = (id, d) => {
    const name = `${d.firstName || ""} ${d.lastName || ""}`.trim() || String(d.fullName || "").trim();
    const phone = String(d.phoneNumber || ""), plate = String(d.vehiclePlate || "");
    return {
      id, name, phone, plate, email: d.email || "",
      vehicle: [d.vehicleBrand, d.vehicleModel, d.vehicleColor].filter(Boolean).join(" "),
      submittedAt: d.kycSubmittedAt || null,
      complete: phone.length >= 10 && plate.length >= 4,
    };
  };
  const labelOf = (n) => {
    const b = path.basename(n).toLowerCase();
    if (b.includes("license") || b.includes("permis")) return "Permis de conduire";
    if (b.includes("idcard") || b.includes("id_card") || b.includes("identit")) return "Pièce d'identité";
    if (b.includes("selfie")) return "Selfie";
    return path.basename(n);
  };
  const checkId = (id) => {
    if (!ID_RE.test(String(id || ""))) throw fail(400, "Chauffeur invalide.");
    return String(id);
  };

  app.get("/agent/kyc/pending", auth, wrap(async (req, res) => {
    const s = await db.collection("drivers").where("kycStatus", "==", "pendingReview").limit(200).get();
    let list = s.docs.map((x) => card(x.id, x.data()));
    if (req.query.all !== "1") list = list.filter((c) => c.complete);
    list.sort((a, b) => String(a.submittedAt || "").localeCompare(String(b.submittedAt || "")));
    res.json({ drivers: list });
  }));

  app.get("/agent/kyc/docs", auth, wrap(async (req, res) => {
    const id = checkId(req.query.id);
    const [files] = await (await getBucket()).getFiles({ prefix: `kyc/${id}/` });
    res.json({
      files: files.filter((f) => !f.name.endsWith("/"))
        .map((f) => ({ name: f.name, label: labelOf(f.name) })),
    });
  }));

  app.get("/agent/kyc/file", auth, wrap(async (req, res) => {
    const id = checkId(req.query.id);
    const name = String(req.query.name || "");
    if (!name.startsWith(`kyc/${id}/`) || name.includes("..")) throw fail(400, "Document invalide.");
    const f = (await getBucket()).file(name);
    const [ok] = await f.exists();
    if (!ok) throw fail(404, "Document introuvable.");
    const [meta] = await f.getMetadata();
    const ct = /^image\//.test(meta.contentType || "") ? meta.contentType : "application/octet-stream";
    res.set({ "Content-Type": ct, "Cache-Control": "private, no-store", "X-Content-Type-Options": "nosniff" });
    f.createReadStream().on("error", () => res.end()).pipe(res);
  }));

  app.post("/agent/kyc/approve", auth, wrap(async (req, res) => {
    const { vehicleClass } = req.body || {};
    const id = checkId((req.body || {}).driverId);
    if (!CLASSES.includes(vehicleClass)) throw fail(400, "Choisissez la gamme du véhicule.");
    const ref = db.collection("drivers").doc(id);
    const snap = await ref.get();
    if (!snap.exists) throw fail(404, "Chauffeur introuvable.");
    const d = snap.data();
    if (d.kycStatus === "approved") return res.json({ duplicate: true });
    if (d.kycStatus !== "pendingReview") throw fail(409, "Ce dossier n'est pas en attente.");
    if (String(d.phoneNumber || "").length < 10 || String(d.vehiclePlate || "").length < 4)
      throw fail(409, "Dossier incomplet : téléphone ou plaque manquant.");
    const [files] = await (await getBucket()).getFiles({ prefix: `kyc/${id}/`, maxResults: 5 });
    if (!files.some((f) => !f.name.endsWith("/")))
      throw fail(409, "Aucun document envoyé par ce chauffeur.");
    await ref.update({
      kycStatus: "approved", vehicleClass,
      kycReviewedAt: FV.serverTimestamp(), kycReviewedBy: req.agent.uid,
      kycReviewedByName: req.agent.name, kycRejectReason: FV.delete(),
    });
    await db.collection("agentKyc").add({
      driverId: id, action: "approved", vehicleClass,
      agentUid: req.agent.uid, agentName: req.agent.name, at: FV.serverTimestamp(),
    });
    res.json({ ok: true });
  }));

  app.post("/agent/kyc/reject", auth, wrap(async (req, res) => {
    const id = checkId((req.body || {}).driverId);
    const reason = String((req.body || {}).reason || "").trim().slice(0, 200);
    if (reason.length < 5) throw fail(400, "Motif du refus trop court.");
    const ref = db.collection("drivers").doc(id);
    const snap = await ref.get();
    if (!snap.exists) throw fail(404, "Chauffeur introuvable.");
    if (snap.data().kycStatus !== "pendingReview") throw fail(409, "Ce dossier n'est pas en attente.");
    await ref.update({
      kycStatus: "rejected", kycRejectReason: reason,
      kycReviewedAt: FV.serverTimestamp(), kycReviewedBy: req.agent.uid,
      kycReviewedByName: req.agent.name,
    });
    await db.collection("agentKyc").add({
      driverId: id, action: "rejected", reason,
      agentUid: req.agent.uid, agentName: req.agent.name, at: FV.serverTimestamp(),
    });
    res.json({ ok: true });
  }));
}
