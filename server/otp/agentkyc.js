// agentkyc.js : validation (KYC) des chauffeurs par les agents
import path from "path";
import { getLoyalty, CFG as LOYALTY } from "./loyalty.js";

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

  const SB_URL = (process.env.SUPABASE_URL || "https://iryohmzcgibgbeacmznq.supabase.co").replace(/\/+$/, "");
  const SB_HOST = new URL(SB_URL).hostname;
  const SB_KEY = process.env.SUPABASE_SERVICE_KEY || "";
  const SB_BUCKET = process.env.KYC_BUCKET || "kyc";
  const TYPE_RE = /^[A-Za-z0-9_]{2,40}$/;
  const okHost = (u) => {
    try { const x = new URL(u); return x.protocol === "https:" && x.hostname === SB_HOST; }
    catch (_) { return false; }
  };
  const sbHeaders = () => ({ Authorization: "Bearer " + SB_KEY, apikey: SB_KEY, "Content-Type": "application/json" });

  // Adresse téléchargeable : lien frais via la clé serveur si disponible, sinon lien enregistré par l'app.
  async function docUrl(d) {
    if (SB_KEY && d.storagePath) {
      const base = String(d.storagePath);
      const folder = base.split("/")[0];
      if (/^[A-Za-z0-9-]{10,64}$/.test(folder)) {
        const lr = await fetch(`${SB_URL}/storage/v1/object/list/${SB_BUCKET}`, {
          method: "POST", headers: sbHeaders(), body: JSON.stringify({ prefix: folder, limit: 50 }),
        });
        if (lr.ok) {
          const items = await lr.json();
          const stem = base.split("/").pop();
          const hit = (items || []).find((o) => o.name === stem || String(o.name).startsWith(stem + "."));
          if (hit) {
            const sr = await fetch(`${SB_URL}/storage/v1/object/sign/${SB_BUCKET}/${folder}/${encodeURIComponent(hit.name)}`, {
              method: "POST", headers: sbHeaders(), body: JSON.stringify({ expiresIn: 120 }),
            });
            if (sr.ok) {
              const j = await sr.json();
              const rel = j.signedURL || j.signedUrl;
              if (rel) return rel.startsWith("http") ? rel : SB_URL + "/storage/v1" + (rel.startsWith("/") ? rel : "/" + rel);
            }
          }
        }
      }
    }
    if (d.signedUrl && okHost(String(d.signedUrl))) return String(d.signedUrl);
    return null;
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

  const extraOf = (d) => ({
    email: d.email || "", birthDate: d.birthDate || "", city: d.city || "",
    licenseNumber: d.licenseNumber || "", licenseExpiry: d.licenseExpiry || "",
    emergencyName: d.emergencyContactName || "", emergencyPhone: d.emergencyContactPhone || "",
    year: d.vehicleYear || "", color: d.vehicleColor || "", seats: d.vehicleSeats || "",
    requested: d.vehicleCategoryRequested || "",
  });

  app.get("/agent/kyc/pending", auth, wrap(async (req, res) => {
    const s = await db.collection("drivers").where("kycStatus", "==", "pendingReview").limit(200).get();
    let list = s.docs.filter((x) => !x.data().deleted).map((x) => ({ ...card(x.id, x.data()), extra: extraOf(x.data()) }));
    if (req.query.all !== "1") list = list.filter((c) => c.complete);
    list.sort((a, b) => String(a.submittedAt || "").localeCompare(String(b.submittedAt || "")));
    res.json({ drivers: list });
  }));

  app.post("/agent/kyc/complete", auth, wrap(async (req, res) => {
    const b = req.body || {};
    const id = checkId(b.driverId);
    const name = String(b.fullName || "").trim().slice(0, 80);
    const model = String(b.vehicleModel || "").trim().slice(0, 60);
    const plate = String(b.vehiclePlate || "").trim().slice(0, 20);
    let d = String(b.phone || "").replace(/\D/g, "");
    if (d.length === 13 && d.startsWith("225")) d = d.slice(3);
    if (name.length < 2) throw fail(400, "Nom requis.");
    if (d.length !== 10) throw fail(400, "Téléphone à 10 chiffres requis.");
    if (plate.length < 4) throw fail(400, "Plaque requise (4 caractères minimum).");
    const ref = db.collection("drivers").doc(id);
    const snap = await ref.get();
    if (!snap.exists) throw fail(404, "Chauffeur introuvable.");
    const upd = { fullName: name, phoneNumber: "+225" + d, vehiclePlate: plate };
    if (model) upd.vehicleModel = model;
    await ref.update(upd);
    await db.collection("agentKyc").add({
      driverId: id, action: "completed",
      agentUid: req.agent.uid, agentName: req.agent.name, at: FV.serverTimestamp(),
    });
    res.json({ ok: true });
  }));

  app.post("/agent/kyc/remove", auth, wrap(async (req, res) => {
    const id = checkId((req.body || {}).driverId);
    const ref = db.collection("drivers").doc(id);
    const snap = await ref.get();
    if (!snap.exists) throw fail(404, "Chauffeur introuvable.");
    await ref.update({
      deleted: true, deletedAt: FV.serverTimestamp(), deletedBy: req.agent.uid,
      isOnline: false, status: "offline",
      kycStatus: "rejected", kycRejectReason: "Compte désactivé.",
    });
    await db.collection("agentKyc").add({
      driverId: id, action: "removed",
      agentUid: req.agent.uid, agentName: req.agent.name, at: FV.serverTimestamp(),
    });
    res.json({ ok: true });
  }));

  app.get("/agent/kyc/docs", auth, wrap(async (req, res) => {
    const id = checkId(req.query.id);
    const s = await db.collection("drivers").doc(id).collection("documents").limit(10).get();
    res.json({ files: s.docs.map((x) => ({ name: x.id, label: labelOf(x.id) })) });
  }));

  app.get("/agent/kyc/file", auth, wrap(async (req, res) => {
    const id = checkId(req.query.id);
    const type = String(req.query.name || "");
    if (!TYPE_RE.test(type)) throw fail(400, "Document invalide.");
    const snap = await db.collection("drivers").doc(id).collection("documents").doc(type).get();
    if (!snap.exists) throw fail(404, "Document introuvable.");
    const url = await docUrl(snap.data());
    if (!url) throw fail(502, "Lien du document indisponible. Demandez au chauffeur de le renvoyer.");
    const r = await fetch(url);
    if (!r.ok) {
      console.error("agent/kyc fichier:", r.status);
      throw fail(502, r.status === 400 || r.status === 403
        ? "Lien expiré : l'accès serveur au stockage doit être configuré."
        : "Document indisponible.");
    }
    const buf = Buffer.from(await r.arrayBuffer());
    if (buf.length > 15 * 1024 * 1024) throw fail(413, "Document trop volumineux.");
    const ct = r.headers.get("content-type") || "";
    res.set({
      "Content-Type": /^image\//.test(ct) ? ct : "application/octet-stream",
      "Cache-Control": "private, no-store", "X-Content-Type-Options": "nosniff",
    }).send(buf);
  }));

  const ENGAGED = ["accepted", "driver_arriving", "arrived", "waiting", "in_progress", "queued"];
  const PRE_TRIP = ["accepted", "driver_arriving", "arrived", "waiting"];
  const tsMs = (t) => (t && t.toMillis ? t.toMillis() : 0);

  // Courses qui retiennent un chauffeur (pour l'équipe).
  app.get("/agent/rides/engaged", auth, wrap(async (req, res) => {
    const s = await db.collection("bookings").where("status", "in", ENGAGED).limit(100).get();
    const rides = [];
    for (const doc of s.docs) {
      const b = doc.data();
      let phone = "", online = false, signalMin = null, name = b.driverName || "";
      if (b.driverId) {
        const d = (await db.collection("drivers").doc(b.driverId).get()).data() || {};
        phone = d.phoneNumber || "";
        name = name || d.fullName || "";
        online = d.isOnline === true;
        const last = Math.max(tsMs(d.locationUpdatedAt), tsMs(d.onlineAt));
        signalMin = last ? Math.round((Date.now() - last) / 60000) : null;
      }
      const since = Math.max(tsMs(b.acceptedAt), tsMs(b.createdAt));
      rides.push({
        id: doc.id, status: b.status, driverId: b.driverId || "", driverName: name, driverPhone: phone,
        clientName: b.clientName || "Client", online, signalMin,
        ageMin: since ? Math.round((Date.now() - since) / 60000) : null,
      });
    }
    rides.sort((a, b) => (b.ageMin || 0) - (a.ageMin || 0));
    res.json({ rides });
  }));

  // Libère un chauffeur (remise en recherche ou annulation).
  // Pénalité de score seulement si l'agent indique une faute du chauffeur (driverFault: true).
  app.post("/agent/rides/release", auth, wrap(async (req, res) => {
    const { bookingId, action, driverFault } = req.body || {};
    let faultDriver = null;
    if (!bookingId || !["release", "cancel"].includes(action)) throw fail(400, "Demande invalide.");
    const ref = db.collection("bookings").doc(String(bookingId));
    const FV = admin.firestore.FieldValue, TS = admin.firestore.Timestamp, del = FV.delete();
    const result = await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const b = snap.data();
      if (!b || !ENGAGED.includes(b.status)) return "deja_libre";
      faultDriver = driverFault === true && b.driverId ? String(b.driverId) : null;
      if (action === "release" && b.status === "in_progress") throw fail(400, "Course en cours : utilisez Annuler.");
      const ageMin = (Date.now() - tsMs(b.createdAt)) / 60000;
      if (action === "release" && PRE_TRIP.includes(b.status) && b.driverId && ageMin <= 30) {
        tx.update(ref, {
          status: "pending", releasedBy: "agent", releaseReason: "libere_par_equipe",
          declinedBy: FV.arrayUnion(b.driverId), offered: [], tried: [],
          dispatchPhase: "searching", dispatchStartedAt: TS.now(), updatedAt: FV.serverTimestamp(),
          driverId: del, driverName: del, driverPhone: del, driverVehicle: del, driverPlate: del,
          driverBrand: del, driverColor: del, driverRating: del, driverLocation: del,
          driverLocationUpdatedAt: del, acceptedAt: del, arrivedAt: del, clientPhone: del, queuedAt: del,
        });
        return "remise_en_recherche";
      }
      tx.update(ref, {
        status: "cancelled", cancelledBy: "agent", cancelReason: "libere_par_equipe",
        releasedBy: "agent", cancelledAt: FV.serverTimestamp(), updatedAt: FV.serverTimestamp(),
      });
      return "annulee";
    });
    console.log("agent: course", String(bookingId).slice(0, 6), action, "->", result);
    if (faultDriver && result !== "deja_libre") {
      await getLoyalty(admin, db).penalty(faultDriver, "release_" + bookingId, LOYALTY.driver.agentRelease,
        "libéré par l'équipe (faute chauffeur)", String(bookingId));
    }
    res.json({ ok: true, result });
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
    const docs = await ref.collection("documents").limit(1).get();
    if (docs.empty) throw fail(409, "Aucun document envoyé par ce chauffeur.");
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
