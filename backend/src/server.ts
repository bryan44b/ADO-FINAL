import { buildApp } from "./app.js";
import { assertConfig, config } from "./config.js";
import { pool } from "./db.js";

async function main() {
  assertConfig();
  const app = await buildApp();

  const shutdown = async (signal: string) => {
    app.log.info(`recibida señal ${signal}, cerrando`);
    await app.close();
    await pool.end();
    process.exit(0);
  };
  process.on("SIGINT", () => void shutdown("SIGINT"));
  process.on("SIGTERM", () => void shutdown("SIGTERM"));

  try {
    await app.listen({ host: config.host, port: config.port });
    app.log.info(`ADO-FINAL API en http://${config.host}:${config.port} · Swagger /docs · App /app/`);
  } catch (err) {
    app.log.error(err);
    process.exit(1);
  }
}

void main();
