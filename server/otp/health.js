export default function mountHealth(app, { db }) {
  app.get("/health", async (_req, res) => {
    try {
      await Promise.race([
        db.collection("agents").limit(1).get(),
        new Promise((_, rej) => setTimeout(() => rej(new Error("timeout")), 4000)),
      ]);
      res.json({ ok: true, uptime: Math.round(process.uptime()) });
    } catch (e) {
      res.status(503).json({ ok: false });
    }
  });
}
