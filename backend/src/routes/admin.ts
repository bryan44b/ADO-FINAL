import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { readFileSync, existsSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { query, one } from "../db.js";
import { HttpError } from "../errors.js";
import { config } from "../config.js";

const int = z.coerce.number().int().positive();
// src/routes y dist/routes quedan a la misma profundidad: ../../public
const PUBLIC_DIR = join(dirname(fileURLToPath(import.meta.url)), "..", "..", "public");

export default async function adminRoutes(app: FastifyInstance) {
  app.get("/api/meta", async () => {
    const stats = await one<{ tablas: number; indices: number; triggers: number }>(
      `SELECT
         (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
           WHERE n.nspname='public' AND c.relkind='r')::int AS tablas,
         (SELECT count(*) FROM pg_indexes WHERE schemaname='public')::int AS indices,
         (SELECT count(*) FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid
            JOIN pg_namespace n ON n.oid=c.relnamespace
           WHERE NOT t.tgisinternal AND n.nspname='public')::int AS triggers`,
    );
    const volumen = await one(
      `SELECT pg_size_pretty(pg_database_size(current_database())) AS tamano,
              current_setting('server_version') AS version,
              current_setting('TimeZone') AS zona_horaria,
              current_database() AS base`,
    );
    const totales = await one(
      `SELECT (SELECT count(*) FROM cliente)::int AS clientes,
              (SELECT count(*) FROM corrida)::int AS corridas,
              (SELECT count(*) FROM boleto)::int AS boletos,
              (SELECT count(*) FROM asiento)::int AS asientos,
              (SELECT count(*) FROM disponibilidad)::int AS disponibilidad,
              (SELECT count(*) FROM pago WHERE estado='aprobado')::int AS pagos_aprobados,
              (SELECT COALESCE(sum(monto),0) FROM pago WHERE estado='aprobado')::numeric AS ingresos`,
    );
    return { ...stats, ...volumen, ...totales, api_version: config.version };
  });

  app.get("/api/meta/schema", async (_req, reply) => {
    const file = join(PUBLIC_DIR, "erd.json");
    if (!existsSync(file)) throw new HttpError(503, "ERD_NO_GENERADO", "Ejecuta database/scripts/generate_erd.mjs");
    reply.type("application/json");
    return readFileSync(file, "utf8");
  });

  app.get("/api/tablas", async () => {
    const rows = await query(
      `SELECT c.relname AS tabla,
              COALESCE(s.n_live_tup,0)::int AS filas,
              pg_size_pretty(pg_total_relation_size(c.oid)) AS tamano,
              (SELECT count(*) FROM pg_attribute a
                WHERE a.attrelid=c.oid AND a.attnum>0 AND NOT a.attisdropped)::int AS columnas,
              obj_description(c.oid,'pg_class') AS comentario
         FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
         LEFT JOIN pg_stat_user_tables s ON s.relid=c.oid
        WHERE n.nspname='public' AND c.relkind='r'
        ORDER BY c.relname`,
    );
    return { total: rows.length, data: rows };
  });

  /** Explorador de tablas de solo lectura con lista blanca del catálogo. */
  app.get("/api/tablas/:tabla", async (req) => {
    const { tabla } = z.object({ tabla: z.string().regex(/^[a-z_][a-z0-9_]*$/) }).parse(req.params);
    const q = z
      .object({
        limite: z.coerce.number().int().min(1).max(500).default(100),
        offset: z.coerce.number().int().min(0).default(0),
      })
      .parse(req.query ?? {});

    const meta = await one<{ relname: string; pk: string | null }>(
      `SELECT c.relname,
              (SELECT a.attname FROM pg_constraint p
                 JOIN pg_attribute a ON a.attrelid=p.conrelid AND a.attnum = p.conkey[1]
                WHERE p.conrelid=c.oid AND p.contype='p' LIMIT 1) AS pk
         FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
        WHERE n.nspname='public' AND c.relkind='r' AND c.relname=$1`,
      [tabla],
    );
    if (!meta) throw new HttpError(404, "TABLA_NO_EXISTE", `La tabla '${tabla}' no existe`);

    const order = meta.pk ? `ORDER BY "${meta.pk}"` : "";
    const data = await query(
      `SELECT * FROM "${meta.relname}" ${order} LIMIT $1 OFFSET $2`,
      [q.limite, q.offset],
    );
    const cols = await query(
      `SELECT a.attname AS columna, format_type(a.atttypid,a.atttypmod) AS tipo,
              a.attnotnull AS no_nulo,
              pg_get_expr(d.adbin,d.adrelid) AS por_defecto
         FROM pg_attribute a
         LEFT JOIN pg_attrdef d ON d.adrelid=a.attrelid AND d.adnum=a.attnum
        WHERE a.attrelid = $1::regclass AND a.attnum>0 AND NOT a.attisdropped
        ORDER BY a.attnum`,
      [meta.relname],
    );
    return { tabla: meta.relname, pk: meta.pk, columnas: cols, total: data.length, offset: q.offset, data };
  });

  /** Consola SQL: una sola sentencia SELECT/WITH, transacción de solo lectura, timeout y tope de filas. */
  app.post("/api/sql", async (req) => {
    if (!config.allowSqlConsole) throw new HttpError(403, "CONSOLA_DESHABILITADA", "Consola SQL deshabilitada");
    const { sql } = z.object({ sql: z.string().min(1).max(5000) }).parse(req.body);
    const limpio = sql.trim().replace(/;+\s*$/, "");
    if (!/^(select|with)\b/i.test(limpio)) throw new HttpError(422, "SOLO_LECTURA", "Solo se permiten consultas SELECT/WITH");
    if (/;/.test(limpio)) throw new HttpError(422, "UNA_SENTENCIA", "Ejecuta una sola sentencia por vez");
    if (/\b(insert|update|delete|alter|drop|truncate|grant|revoke|create|copy|vacuum)\b/i.test(limpio)) {
      throw new HttpError(422, "SOLO_LECTURA", "La consola es de solo lectura");
    }

    const client = await (await import("../db.js")).pool.connect();
    const started = performance.now();
    try {
      await client.query("BEGIN READ ONLY");
      await client.query("SET LOCAL statement_timeout = '5s'");
      const res = await client.query(limpio);
      await client.query("ROLLBACK");
      return {
        filas: res.rowCount ?? 0,
        columnas: res.fields.map((f) => f.name),
        duracion_ms: Math.round((performance.now() - started) * 100) / 100,
        data: res.rows.slice(0, 500),
      };
    } finally {
      client.release();
    }
  });

  app.get("/api/admin/reportes", async () => {
    const resumen = await one(
      `SELECT (SELECT COALESCE(sum(p.monto),0) FROM pago p WHERE p.estado='aprobado') AS ingresos_totales,
              (SELECT count(*) FROM pago WHERE estado='aprobado')::int AS pagos_aprobados,
              (SELECT count(*) FROM pago WHERE estado='rechazado')::int AS pagos_rechazados,
              (SELECT count(*) FROM boleto WHERE estado='vigente')::int AS boletos_vigentes,
              (SELECT count(*) FROM boleto WHERE estado='cancelado')::int AS boletos_cancelados,
              (SELECT COALESCE(sum(monto_reembolso),0) FROM cancelacion) AS reembolsos,
              (SELECT count(*) FROM carrito_reservacion WHERE estado='pendiente' AND expira_en > now())::int AS reservas_activas,
              (SELECT COALESCE(sum(saldo),0) FROM saldo_max) AS saldo_monedero`,
    );
    const ventasPorDia = await query(
      `SELECT dia, sum(monto) AS monto, sum(pagos)::int AS pagos
         FROM vw_ingresos_diarios
        WHERE dia >= current_date - 30
        GROUP BY dia ORDER BY dia`,
    );
    const porMetodo = await query(
      `SELECT metodo_pago, count(*)::int AS pagos, sum(monto) AS monto
         FROM pago WHERE estado='aprobado' GROUP BY metodo_pago ORDER BY monto DESC`,
    );
    const topRutas = await query(
      `SELECT r.nombre AS ruta, count(b.boleto_id)::int AS boletos, sum(dc.precio) AS ingresos
         FROM boleto b
         JOIN detalle_carrito dc ON dc.detalle_id=b.detalle_id
         JOIN detalle_disponibilidad dd ON dd.detalle_id=dc.detalle_id
         JOIN disponibilidad d ON d.disponibilidad_id=dd.disponibilidad_id
         JOIN tramo t ON t.tramo_id=d.tramo_id
         JOIN ruta r ON r.ruta_id=t.ruta_id
        WHERE b.estado <> 'cancelado'
        GROUP BY r.nombre ORDER BY ingresos DESC NULLS LAST LIMIT 10`,
    );
    const ocupacion = await query(
      `SELECT corrida_id, fecha_hora_salida, ruta, asientos_vendidos, asientos_total,
              round(100.0*asientos_vendidos/NULLIF(asientos_total,0),1) AS ocupacion_pct
         FROM vw_ocupacion
        WHERE fecha_hora_salida > now()
        ORDER BY ocupacion_pct DESC NULLS LAST LIMIT 10`,
    );
    const cancelaciones = await query(
      `SELECT date_trunc('month', fecha_cancelacion)::date AS mes,
              count(*)::int AS cancelaciones, sum(monto_reembolso) AS monto
         FROM cancelacion GROUP BY 1 ORDER BY 1 DESC LIMIT 12`,
    );
    return { resumen, ventas_por_dia: ventasPorDia, por_metodo: porMetodo, top_rutas: topRutas, ocupacion, cancelaciones };
  });

  app.get("/api/admin/actividad", async () => {
    const sesiones = await query(
      `SELECT pid, usename, application_name, state,
              now() - query_start AS duracion, left(query, 120) AS consulta
         FROM pg_stat_activity
        WHERE datname = current_database() AND pid <> pg_backend_pid()
        ORDER BY query_start NULLS LAST LIMIT 20`,
    );
    const bloqueos = await query(
      `SELECT blocked.pid AS pid_bloqueado, blocking.pid AS pid_bloqueante,
              left(blocked.query,80) AS consulta_bloqueada
         FROM pg_stat_activity blocked
         JOIN pg_stat_activity blocking
           ON blocking.pid = ANY(pg_blocking_pids(blocked.pid))
        LIMIT 20`,
    );
    return { sesiones, bloqueos };
  });

  app.get("/api/health", async (_req, reply) => {
    try {
      const row = await one<{ ok: number; version: string }>(
        `SELECT 1 AS ok, current_setting('server_version') AS version`,
      );
      return { status: "ok", db: "up", postgres: row?.version, timestamp: new Date().toISOString() };
    } catch {
      reply.code(503);
      return { status: "degraded", db: "down", timestamp: new Date().toISOString() };
    }
  });
}
