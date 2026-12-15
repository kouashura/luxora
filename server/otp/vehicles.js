// vehicles.js : catégories de véhicules (berline, suv, van, limousine)
export const CATEGORIES = ["berline", "suv", "van", "limousine"];

const norm = (s) =>
  String(s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9]+/g, " ").trim();

// Le premier motif qui correspond l'emporte. À compléter avec tes modèles.
const RULES = [
  ["limousine", /\b(classe|class) s\b|\bmaybach\b|\bs ?(350|400|450|500|560|580|600)\b|\bserie 7\b|\b7 series\b|\baudi a8\b|\blexus ls\b|\bphantom\b|\bghost\b|\bflying spur\b|\blimousine\b|\bstretch\b/],
  ["van", /\b(classe|class) v\b|\bvito\b|\bviano\b|\bsprinter\b|\bhiace\b|\balphard\b|\bvellfire\b|\bsienna\b|\bh ?1\b|\bstaria\b|\bcaravelle\b|\bmultivan\b|\btransit\b|\btraveller\b|\bspacetourer\b|\bminibus\b|\bvan\b/],
  ["suv", /\brange rover\b|\bvelar\b|\bevoque\b|\bdiscovery\b|\bdefender\b|\bland cruiser\b|\bprado\b|\brav ?4\b|\bfortuner\b|\bhighlander\b|\bgl[abces]\b|\bclasse g\b|\bg ?63\b|\bx[1-7]\b|\bq[2-8]\b|\blexus (lx|rx|gx|nx)\b|\bsanta fe\b|\btucson\b|\bsorento\b|\bsportage\b|\bpatrol\b|\bcayenne\b|\bmacan\b|\bescalade\b|\bsuv\b|\b4x4\b/],
  ["berline", /\b(classe|class) [ce]\b|\bserie [345]\b|\b[345] series\b|\ba[46]\b|\blexus (es|is)\b|\bcamry\b|\bcorolla\b|\bavalon\b|\bsonata\b|\belantra\b|\boptima\b|\bk5\b|\bpassat\b|\baccord\b|\bberline\b|\bsedan\b/],
];

export function categoryOf(brand, model) {
  const t = norm(`${brand || ""} ${model || ""}`);
  if (!t) return null;
  for (const [cat, re] of RULES) if (re.test(t)) return cat;
  return null;
}

export function normalizeCategory(v) {
  const t = norm(v);
  if (!t) return null;
  if (/limo/.test(t)) return "limousine";
  if (/\bvan\b|minibus|monospace/.test(t)) return "van";
  if (/suv|4x4|crossover/.test(t)) return "suv";
  if (/berline|sedan/.test(t)) return "berline";
  return null;
}

// Correspondance explicite si besoin : VEHICLE_ID_MAP='{"classe-s":"limousine"}'
let idMap = {};
try { idMap = JSON.parse(process.env.VEHICLE_ID_MAP || "{}"); }
catch { console.error("VEHICLE_ID_MAP invalide"); }

export function bookingCategory(b) {
  const id = String((b && b.vehicleId) || "");
  return (
    normalizeCategory(b && b.vehicleCategory) ||
    normalizeCategory(idMap[id]) ||
    normalizeCategory(id) ||
    categoryOf("", id)
  );
}

export function driverCategory(d) {
  if (!d) return null;
  // Seule la catégorie validée par Luxora compte (jamais le texte saisi par le chauffeur).
  if (String(d.kycStatus || "") !== "approved" && String(d.vehicleStatus || "") !== "approved") return null;
  return normalizeCategory(d.vehicleClass) || normalizeCategory(d.vehicleCategory);
}
