import "dotenv/config";
import { readFileSync, existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

/**
 * Configuración por variables de entorno. Nunca se codifican credenciales.
 * Orden: backend/.env -> $ADO_ENV_FILE (~/.config/ado/ado.env) -> entorno del proceso.
 */
function loadAdoEnv(): void {
  const file = process.env.ADO_ENV_FILE ?? join(homedir(), ".config", "ado", "ado.env");
  if (!existsSync(file)) return;
  for (const raw of readFileSync(file, "utf8").split("\n")) {
    const line = raw.trim();
    if (!line || line.startsWith("#")) continue;
    const eq = line.indexOf("=");
    if (eq < 0) continue;
    const key = line.slice(0, eq).trim();
    const value = line.slice(eq + 1).trim();
    if (!process.env[key] && process.env[key] !== "") process.env[key] = value;
  }
}

loadAdoEnv();

const num = (v: string | undefined, def: number): number => {
  const n = Number(v);
  return Number.isFinite(n) && n > 0 ? n : def;
};

export const config = {
  host: process.env.HOST ?? "127.0.0.1",
  port: num(process.env.PORT, 8090),
  db: {
    host: process.env.PGHOST ?? process.env.ADO_DB_HOST ?? "127.0.0.1",
    port: num(process.env.PGPORT ?? process.env.ADO_DB_PORT, 5435),
    database: process.env.PGDATABASE ?? process.env.ADO_DB_NAME ?? "ado_final",
    user: process.env.PGUSER ?? process.env.ADO_DB_USER ?? "ado_admin",
    password: process.env.PGPASSWORD ?? process.env.POSTGRES_PASSWORD ?? "",
    max: num(process.env.PGPOOL_MAX, 10),
    idleTimeoutMillis: 30_000,
    connectionTimeoutMillis: 5_000,
  },
  // Si ADO_API_KEY está definida, las rutas de escritura exigen X-API-Key.
  apiKey: process.env.ADO_API_KEY ?? "",
  allowSqlConsole: (process.env.ADO_SQL_CONSOLE ?? "1") === "1",
  reservationMinutes: Math.min(num(process.env.ADO_RESERVA_MIN, 15), 120),
  facturacionSimulada: (process.env.ADO_FACTURACION_SIMULADA ?? "1") === "1",
  version: "1.0.0",
} as const;

export function assertConfig(): void {
  if (!config.db.password) {
    throw new Error("Falta PGPASSWORD/POSTGRES_PASSWORD. Revisa backend/.env o ~/.config/ado/ado.env");
  }
}
