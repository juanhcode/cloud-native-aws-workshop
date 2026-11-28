// cloud-native-demo
// Aplicación mínima para el workshop "Cloud Native en AWS".
// Endpoints:
//   GET /        -> página de bienvenida con información del entorno
//   GET /health  -> health check (lo usa ECS para saber si el contenedor está sano)
//   GET /info    -> la misma información del entorno, en JSON

const express = require("express");
const os = require("os");

const app = express();
const PORT = Number(process.env.PORT) || 8080;
const APP_VERSION = process.env.APP_VERSION || "1.0.0";
const STARTED_AT = new Date();

// En ECS/Fargate el agente inyecta esta variable con la URL del Task Metadata Endpoint v4.
// Localmente no existe, por eso la app funciona igual fuera de AWS.
const METADATA_URI = process.env.ECS_CONTAINER_METADATA_URI_V4;

async function getEcsMetadata() {
  if (!METADATA_URI) return null;
  try {
    const res = await fetch(`${METADATA_URI}/task`, { signal: AbortSignal.timeout(1000) });
    if (!res.ok) return null;
    const t = await res.json();
    return {
      cluster: t.Cluster,
      taskArn: t.TaskARN,
      family: `${t.Family}:${t.Revision}`,
      availabilityZone: t.AvailabilityZone,
      launchType: t.LaunchType,
      cpu: t.Limits && t.Limits.CPU,
      memoryMiB: t.Limits && t.Limits.Memory,
    };
  } catch {
    return null;
  }
}

async function environmentInfo() {
  const ecs = await getEcsMetadata();
  return {
    app: "cloud-native-demo",
    version: APP_VERSION,
    runtime: ecs ? "Amazon ECS on AWS Fargate" : "Local / Docker",
    hostname: os.hostname(),
    platform: `${os.platform()}/${os.arch()}`,
    node: process.version,
    region: process.env.AWS_REGION || "n/a",
    startedAt: STARTED_AT.toISOString(),
    uptimeSeconds: Math.round(process.uptime()),
    ecs,
  };
}

// Log simple de cada petición: en ECS termina en CloudWatch Logs vía awslogs.
app.use((req, res, next) => {
  const start = Date.now();
  res.on("finish", () => {
    console.log(JSON.stringify({
      level: "info", method: req.method, path: req.path,
      status: res.statusCode, ms: Date.now() - start,
    }));
  });
  next();
});

app.get("/health", (req, res) => {
  res.json({ status: "ok", uptimeSeconds: Math.round(process.uptime()) });
});

app.get("/info", async (req, res) => {
  res.json(await environmentInfo());
});

app.get("/", async (req, res) => {
  const info = await environmentInfo();
  const rows = [
    ["Runtime", info.runtime],
    ["Versión", info.version],
    ["Hostname", info.hostname],
    ["Plataforma", info.platform],
    ["Node.js", info.node],
    ["Región", info.region],
    ["Zona de disponibilidad", info.ecs ? info.ecs.availabilityZone : "n/a"],
    ["Task Definition", info.ecs ? info.ecs.family : "n/a"],
    ["Iniciado", info.startedAt],
  ]
    .map(([k, v]) => `<tr><th>${k}</th><td>${String(v)}</td></tr>`)
    .join("");

  res.type("html").send(`<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>cloud-native-demo</title>
<style>
  body{margin:0;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:#151D25;color:#fff;
       display:flex;min-height:100vh;align-items:center;justify-content:center}
  main{max-width:720px;padding:32px}
  h1{font-size:2rem;margin:0 0 4px} .tag{color:#FF9900;font-weight:600;letter-spacing:.04em}
  p{color:#c9d1d9} table{border-collapse:collapse;width:100%;margin-top:20px}
  th,td{text-align:left;padding:8px 12px;border-bottom:1px solid #2b3642;font-size:.95rem}
  th{color:#41B3FF;width:40%} a{color:#00E582}
</style></head>
<body><main>
  <div class="tag">AWS STUDENT BUILDER GROUP · UNIVALLE</div>
  <h1>¡Hola desde Cloud Native en AWS! 🚀</h1>
  <p>Esta aplicación corre en un contenedor publicado en <b>Amazon ECR</b> y ejecutado por <b>Amazon ECS</b> sobre <b>AWS Fargate</b>.</p>
  <table>${rows}</table>
  <p>Health check: <a href="/health">/health</a> · JSON: <a href="/info">/info</a></p>
</main></body></html>`);
});

const server = app.listen(PORT, () => {
  console.log(JSON.stringify({ level: "info", msg: `cloud-native-demo escuchando en el puerto ${PORT}` }));
});

// ECS envía SIGTERM al detener una tarea: cerramos conexiones de forma ordenada.
process.on("SIGTERM", () => {
  console.log(JSON.stringify({ level: "info", msg: "SIGTERM recibido, cerrando servidor" }));
  server.close(() => process.exit(0));
});
