import pg from "pg";
import { config } from "./config.js";

const { Pool } = pg;

// Las columnas DATE/TIMESTAMP se devuelven como texto para no reinterpretar zonas horarias.
// El backend y PostgreSQL comparten America/Mexico_City.
pg.types.setTypeParser(1082, (v: string) => v);
pg.types.setTypeParser(1114, (v: string) => v);
pg.types.setTypeParser(1184, (v: string) => v);

export const pool = new Pool({
  host: config.db.host,
  port: config.db.port,
  database: config.db.database,
  user: config.db.user,
  password: config.db.password,
  max: config.db.max,
  idleTimeoutMillis: config.db.idleTimeoutMillis,
  connectionTimeoutMillis: config.db.connectionTimeoutMillis,
  application_name: "ado-final-api",
});

pool.on("error", (err) => {
  console.error(JSON.stringify({ level: "error", msg: "pool error", err: err.message }));
});

export type Tx = pg.PoolClient;

/** Ejecuta una función dentro de una transacción atómica, con rollback ante cualquier error. */
export async function withTransaction<T>(fn: (tx: Tx) => Promise<T>, isolation = "READ COMMITTED"): Promise<T> {
  const tx = await pool.connect();
  try {
    await tx.query(`BEGIN ISOLATION LEVEL ${isolation}`);
    const result = await fn(tx);
    await tx.query("COMMIT");
    return result;
  } catch (error) {
    try { await tx.query("ROLLBACK"); } catch { /* conexión ya abortada */ }
    throw error;
  } finally {
    tx.release();
  }
}

export async function query<T extends pg.QueryResultRow = pg.QueryResultRow>(
  text: string,
  params: unknown[] = [],
): Promise<T[]> {
  const res = await pool.query<T>(text, params as never[]);
  return res.rows;
}

export async function one<T extends pg.QueryResultRow = pg.QueryResultRow>(
  text: string,
  params: unknown[] = [],
): Promise<T | null> {
  const rows = await query<T>(text, params);
  return rows[0] ?? null;
}
