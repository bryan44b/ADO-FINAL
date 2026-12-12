#!/usr/bin/env node
/**
 * Verifica la réplica: compara filas en PostgreSQL con documentos en MongoDB.
 * Solo lectura en ambos motores.
 */
import pg from "pg";
import { MongoClient } from "mongodb";
import { readFileSync, existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

function loadEnv() {
  const file = process.env.ADO_ENV_FILE ?? join(homedir(), ".config", "ado", ".env");
  const real = existsSync(file) ? file : join(homedir(), ".config", "ado", "ado.env");
  if (!existsSync(real)) return;
  for (const raw of readFileSync(real, "utf8").split("\n")) {
    const line = raw.trim();
    if (!line || line.startsWith("#")) continue;
    const i = line.indexOf("=");
    if (i < 0) continue;
    const k = line.slice(0, i).trim();
    if (process.env[k] === undefined) process.env[k] = line.slice(i + 1).trim();
  }
}
loadEnv();

const pgc = new pg.Client({
  host: process.env.PGHOST ?? "127.0.0.1",
  port: Number(process.env.PGPORT ?? 5435),
  database: process.env.PGDATABASE ?? "ado_final",
  user: process.env.PGUSER ?? "ado_admin",
  password: process.env.PGPASSWORD ?? process.env.POSTGRES_PASSWORD,
});
const mongoc = new MongoClient(process.env.MONGO_URI ?? "mongodb://127.0.0.1:27017");
const dbName = process.env.MONGO_DB ?? "ado_final";

const fmt = (n) => n.toLocaleString("es-MX");

const { rows } = await pgc.connect().then(async () => {
  const r = await pgc.query(`
    SELECT c.relname AS tabla
      FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
     WHERE n.nspname='public' AND c.relkind='r' ORDER BY c.relname`);
  return r;
});
await mongoc.connect();
const db = mongoc.db(dbName);

let ok = 0, fail = 0, totalPg = 0, totalMongo = 0;
const filas = [];
for (const { tabla } of rows) {
  const { rows: c } = await pgc.query(`SELECT count(*)::bigint AS n FROM "${tabla}"`);
  const pgN = Number(c[0].n);
  const mongoN = await db.collection(tabla).countDocuments();
  totalPg += pgN; totalMongo += mongoN;
  const igual = pgN === mongoN;
  igual ? ok++ : fail++;
  filas.push({ tabla, postgres: pgN, mongodb: mongoN, estado: igual ? "OK" : "DIFERENTE" });
}

console.log("\n  Tabla                        PostgreSQL      MongoDB   Estado");
console.log("  " + "─".repeat(66));
for (const f of filas) {
  console.log(
    `  ${f.tabla.padEnd(28)} ${fmt(f.postgres).padStart(12)} ${fmt(f.mongodb).padStart(13)}   ${f.estado}`,
  );
}
console.log("  " + "─".repeat(66));
console.log(`  ${"TOTAL".padEnd(28)} ${fmt(totalPg).padStart(12)} ${fmt(totalMongo).padStart(13)}`);
console.log(`\n  ${ok} colecciones OK · ${fail} con diferencias\n`);

const meta = await db.collection("_meta").findOne({ _id: "sync" });
if (meta) console.log(`  Última sincronización: ${meta.actualizado.toISOString()}`);

await mongoc.close();
await pgc.end();
process.exit(fail === 0 ? 0 : 1);
