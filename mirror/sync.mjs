#!/usr/bin/env node
/**
 * Réplica de solo lectura: PostgreSQL (ado_final) → MongoDB (ado_final).
 * No escribe en PostgreSQL. Cada tabla se copia a una colección con el mismo nombre.
 *
 * Uso:
 *   node sync.mjs                 # todas las tablas, recreando colecciones
 *   node sync.mjs --only boleto,cliente
 *   node sync.mjs --append        # no borra, solo añade/actualiza
 *   node sync.mjs --max 10000     # limita filas por tabla (para pruebas)
 *   node sync.mjs --skip disponibilidad,asiento   # omite tablas grandes (útil en Atlas M0)
 *
 * Variables: PGHOST, PGPORT, PGDATABASE, PGUSER, PGPASSWORD, MONGO_URI
 */
import pg from "pg";
import Cursor from "pg-cursor";
import { MongoClient } from "mongodb";
import { readFileSync, existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

// --- configuración: misma fuente que la API ---
function loadEnv() {
  const file = process.env.ADO_ENV_FILE ?? join(homedir(), ".config", "ado", "ado.env");
  if (existsSync(file)) {
    for (const raw of readFileSync(file, "utf8").split("\n")) {
      const line = raw.trim();
      if (!line || line.startsWith("#")) continue;
      const i = line.indexOf("=");
      if (i < 0) continue;
      const k = line.slice(0, i).trim();
      if (process.env[k] === undefined) process.env[k] = line.slice(i + 1).trim();
    }
  }
}
loadEnv();

const args = process.argv.slice(2);
const opt = (name, def = null) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 ? (args[i + 1] && !args[i + 1].startsWith("--") ? args[i + 1] : true) : def;
};
const ONLY = opt("only") ? String(opt("only")).split(",") : null;
const SKIP = opt("skip") ? String(opt("skip")).split(",") : [];
const APPEND = Boolean(opt("append", false));
const MAX_ROWS = Number(opt("max", 0)) || 0;
const BATCH = Number(opt("batch", 2000)) || 2000;
const MONGO_URI = process.env.MONGO_URI ?? "mongodb://127.0.0.1:27018";
const MONGO_DB = process.env.MONGO_DB ?? "ado_final";

const pgClient = new pg.Client({
  host: process.env.PGHOST ?? "127.0.0.1",
  port: Number(process.env.PGPORT ?? 5435),
  database: process.env.PGDATABASE ?? "ado_final",
  user: process.env.PGUSER ?? "ado_admin",
  password: process.env.PGPASSWORD ?? process.env.POSTGRES_PASSWORD,
  application_name: "ado-mongo-mirror",
});

const mongo = new MongoClient(MONGO_URI);

const fmt = (n) => n.toLocaleString("es-MX");
const log = (msg) => console.log(`[${new Date().toISOString().slice(11, 19)}] ${msg}`);

/** Convierte un valor de PostgreSQL a algo natural en BSON. */
function convertir(col, tipo, valor) {
  if (valor === null || valor === undefined) return null;
  const t = tipo.toLowerCase();
  if (t.startsWith("numeric") || t === "real" || t === "double precision") {
    const n = Number(valor);
    return Number.isFinite(n) ? n : String(valor);
  }
  if (t === "bigint") {
    const n = Number(valor);
    return Number.isSafeInteger(n) ? n : String(valor);
  }
  if (valor instanceof Date) return valor;
  return valor;
}

async function inspect() {
  const { rows } = await pgClient.query(`
    SELECT c.relname AS tabla,
           a.attname AS columna,
           format_type(a.atttypid, a.atttypmod) AS tipo,
           a.attnum AS orden,
           (a.attnum = ANY(p.conkey)) AS es_pk,
           array_position(p.conkey, a.attnum) AS pk_pos
      FROM pg_class c
      JOIN pg_namespace n ON n.oid = c.relnamespace
      JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
      LEFT JOIN pg_constraint p ON p.conrelid = c.oid AND p.contype = 'p'
     WHERE n.nspname = 'public' AND c.relkind = 'r'
     ORDER BY c.relname, a.attnum`);
  const tablas = new Map();
  for (const r of rows) {
    if (!tablas.has(r.tabla)) tablas.set(r.tabla, { nombre: r.tabla, columnas: [], pk: [] });
    tablas.get(r.tabla).columnas.push({ nombre: r.columna, tipo: r.tipo });
    if (r.es_pk) tablas.get(r.tabla).pk.push({ nombre: r.columna, pos: r.pk_pos });
  }
  for (const t of tablas.values()) t.pk.sort((a, b) => a.pos - b.pos);
  return [...tablas.values()];
}

function clave(tabla, doc) {
  if (tabla.pk.length === 1) {
    const v = doc[tabla.pk[0].nombre];
    return typeof v === "number" || typeof v === "string" ? v : String(v);
  }
  return tabla.pk.map((p) => doc[p.nombre]).join("|");
}

async function copiarTabla(db, tabla) {
  const col = await db.collection(tabla.nombre);
  const cols = tabla.columnas.map((c) => `"${c.nombre}"`).join(", ");
  const order = tabla.pk.map((p) => `"${p.nombre}"`).join(", ");
  const sql = `SELECT ${cols} FROM "${tabla.nombre}"${order ? ` ORDER BY ${order}` : ""}`;
  const cursor = pgClient.query(new Cursor(sql));
  let total = 0;
  const inicio = Date.now();
  try {
    for (;;) {
      const filas = await cursor.read(BATCH);
      if (!filas.length) break;
      const docs = filas.map((fila) => {
        const doc = { _id: null };
        for (const c of tabla.columnas) doc[c.nombre] = convertir(c.nombre, c.tipo, fila[c.nombre]);
        doc._id = clave(tabla, doc);
        return doc;
      });
      try {
        await col.insertMany(docs, { ordered: false });
      } catch (e) {
        if (e.code !== 11000) throw e; // duplicados: se ignoran (reanudable)
      }
      total += docs.length;
      if (MAX_ROWS && total >= MAX_ROWS) break;
      if (total % (BATCH * 10) === 0) {
        const seg = (Date.now() - inicio) / 1000;
        log(`  ${tabla.nombre}: ${fmt(total)} docs (${fmt(Math.round(total / seg))}/s)`);
      }
    }
  } finally {
    await cursor.close();
  }
  return total;
}

async function main() {
  log(`PostgreSQL ${process.env.PGHOST ?? "127.0.0.1"}:${process.env.PGPORT ?? 5435}/${process.env.PGDATABASE ?? "ado_final"} → MongoDB ${MONGO_URI}/${MONGO_DB}`);
  await pgClient.connect();
  await mongo.connect();
  const db = mongo.db(MONGO_DB);

  const tablas = (await inspect()).filter(
    (t) => (!ONLY || ONLY.includes(t.nombre)) && !SKIP.includes(t.nombre),
  );
  log(`${tablas.length} tablas a replicar${APPEND ? " (modo append)" : " (recreando colecciones)"}`);

  const resumen = [];
  for (const tabla of tablas) {
    const inicio = Date.now();
    if (!APPEND) {
      const existe = await db.listCollections({ name: tabla.nombre }).hasNext();
      if (existe) await db.collection(tabla.nombre).drop();
    }
    await db.createCollection(tabla.nombre).catch((e) => {
      if (e.codeName !== "NamespaceExists") throw e;
    });
    const n = await copiarTabla(db, tabla);
    const seg = ((Date.now() - inicio) / 1000).toFixed(1);
    log(`✓ ${tabla.nombre}: ${fmt(n)} documentos (${seg}s)`);
    resumen.push({ tabla: tabla.nombre, documentos: n, segundos: Number(seg) });
  }

  // Índices útiles para navegar la réplica.
  const indices = [
    ["boleto", { detalle_id: 1 }],
    ["boleto", { folio_factura: 1 }],
    ["detalle_carrito", { reservacion_id: 1 }],
    ["detalle_carrito", { tarifa_id: 1 }],
    ["detalle_disponibilidad", { disponibilidad_id: 1 }],
    ["disponibilidad", { asiento_id: 1 }],
    ["disponibilidad", { tramo_id: 1 }],
    ["asiento", { corrida_id: 1 }],
    ["pago", { reservacion_id: 1 }],
    ["carrito_reservacion", { cliente_id: 1 }],
    ["corrida", { ruta_id: 1 }],
    ["corrida", { fecha_hora_salida: 1 }],
    ["tramo", { ruta_id: 1 }],
    ["tarifa", { terminal_origen_id: 1, terminal_destino_id: 1 }],
    ["empleado", { terminal_id: 1 }],
  ];
  for (const [col, spec] of indices) {
    if (!tablas.some((t) => t.nombre === col)) continue;
    await db.collection(col).createIndex(spec).catch(() => {});
  }

  await db.collection("_meta").replaceOne(
    { _id: "sync" },
    {
      _id: "sync",
      origen: "PostgreSQL ado_final",
      actualizado: new Date(),
      tablas: resumen.length,
      documentos: resumen.reduce((s, r) => s + r.documentos, 0),
      detalle: resumen,
    },
    { upsert: true },
  );

  const total = resumen.reduce((s, r) => s + r.documentos, 0);
  log(`Listo: ${fmt(total)} documentos en ${resumen.length} colecciones.`);
  await mongo.close();
  await pgClient.end();
}

main().catch(async (e) => {
  console.error("ERROR:", e.message);
  try { await mongo.close(); } catch {}
  try { await pgClient.end(); } catch {}
  process.exit(1);
});
