export default function mountWavePages(app) {
  const page = (title, msg) => `<!doctype html><html lang="fr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>LUXORA</title>
<style>body{margin:0;font:17px system-ui,sans-serif;background:#0d0d0f;color:#eee;display:flex;min-height:100vh;align-items:center;justify-content:center;text-align:center;padding:24px}
h1{color:#d8c08a;font-size:20px;letter-spacing:.1em}p{color:#bbb;line-height:1.5}</style></head>
<body><div><h1>${title}</h1><p>${msg}</p></div></body></html>`;
  const send = (res, html) => res.set("Cache-Control", "no-store").type("html").send(html);
  app.get("/pay/wave/success", (_req, res) => send(res, page("PAIEMENT REÇU",
    "Retournez dans l'application LUXORA. Votre solde est mis à jour dans quelques instants.")));
  app.get("/pay/wave/error", (_req, res) => send(res, page("PAIEMENT NON ABOUTI",
    "Le paiement Wave n'a pas été effectué. Retournez dans l'application LUXORA et réessayez.")));
}
