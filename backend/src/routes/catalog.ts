import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { query, one } from "../db.js";
import { asientosDeCorrida } from "../services/booking.js";
import { HttpError } from "../errors.js";

const int = z.coerce.number().int().positive();

export default async function catalogRoutes(app: FastifyInstance) {
  app.get("/api/terminales", async () => {
    const rows = await query(
      `SELECT t.terminal_id, t.nombre, t.direccion, c.ciudad_id, c.nombre AS ciudad,
              e.estado_id, e.nombre AS estado, e.codigo_estado
         FROM terminal t
         JOIN ciudad c ON c.ciudad_id = t.ciudad_id
         JOIN estado e ON e.estado_id = c.estado_id
        ORDER BY e.nombre, c.nombre, t.nombre`,
    );
    return { total: rows.length, data: rows };
  });

  app.get("/api/rutas", async (req) => {
    const q = z.object({ origen: int.optional(), destino: int.optional() }).parse(req.query ?? {});
    const rows = await query(
      `SELECT r.ruta_id, r.nombre,
              count(tr.tramo_id)::int AS tramos,
              min(t_o.nombre) AS primer_origen,
              max(t_d.nombre) AS ultimo_destino
         FROM ruta r
         JOIN tramo tr ON tr.ruta_id = r.ruta_id
         JOIN terminal t_o ON t_o.terminal_id = tr.terminal_origen_id
         JOIN terminal t_d ON t_d.terminal_id = tr.terminal_destino_id
        WHERE ($1::int IS NULL OR EXISTS (SELECT 1 FROM tramo x WHERE x.ruta_id=r.ruta_id AND x.terminal_origen_id=$1))
          AND ($2::int IS NULL OR EXISTS (SELECT 1 FROM tramo x WHERE x.ruta_id=r.ruta_id AND x.terminal_destino_id=$2))
        GROUP BY r.ruta_id, r.nombre
        ORDER BY r.nombre`,
      [q.origen ?? null, q.destino ?? null],
    );
    return { total: rows.length, data: rows };
  });

  /** Búsqueda de corridas vendibles por origen, destino, fecha y marca. */
  app.get("/api/corridas", async (req) => {
    const q = z
      .object({
        origen: int,
        destino: int,
        fecha: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
        marca_id: int.optional(),
        limite: z.coerce.number().int().min(1).max(200).default(50),
      })
      .parse(req.query ?? {});

    const rows = await query(
      `WITH seg AS (
         SELECT ruta_id,
                min(secuencia) FILTER (WHERE terminal_origen_id = $1) AS s0,
                max(secuencia) FILTER (WHERE terminal_destino_id = $2) AS s1
           FROM tramo GROUP BY ruta_id
       )
       SELECT o.corrida_id, o.fecha_hora_salida, o.ruta, o.marca, o.clase_servicio,
              o.matricula, o.numero_asientos, o.origen, o.destino,
              o.minutos_viaje,
              (SELECT count(*) FROM asiento s WHERE s.corrida_id = o.corrida_id)::int AS asientos,
              (SELECT count(DISTINCT s.asiento_id)
                 FROM asiento s
                 JOIN disponibilidad d ON d.asiento_id = s.asiento_id
                 JOIN tramo t ON t.tramo_id = d.tramo_id
                WHERE s.corrida_id = o.corrida_id AND d.estado = 'libre'
                  AND t.ruta_id = o.ruta_id AND t.secuencia BETWEEN o.sec_origen AND o.sec_destino)::int AS asientos_libres
         FROM vw_oferta o
         JOIN seg ON seg.ruta_id = o.ruta_id AND seg.s0 <= seg.s1
        WHERE o.estado_corrida IN ('programada','abordando')
          AND o.fecha_hora_salida > now()
          AND o.origen_id = $1 AND o.destino_id = $2
          AND ($3::date IS NULL OR o.fecha_hora_salida::date = $3::date)
          AND ($4::int  IS NULL OR o.marca_id = $4)
        ORDER BY o.fecha_hora_salida
        LIMIT $5`,
      [q.origen, q.destino, q.fecha ?? null, q.marca_id ?? null, q.limite],
    );
    return { total: rows.length, data: rows };
  });

  app.get("/api/corridas/:id", async (req) => {
    const { id } = z.object({ id: int }).parse(req.params);
    const row = await one(`SELECT * FROM vw_ocupacion WHERE corrida_id = $1`, [id]);
    if (!row) throw new HttpError(404, "CORRIDA_NO_EXISTE", "Corrida no encontrada");
    return row;
  });

  app.get("/api/corridas/:id/asientos", async (req) => {
    const { id } = z.object({ id: int }).parse(req.params);
    const q = z.object({ origen: int, destino: int }).parse(req.query ?? {});
    const res = await asientosDeCorrida(id, q.origen, q.destino);
    return { corrida_id: id, origen_id: q.origen, destino_id: q.destino, ...res };
  });

  app.get("/api/tarifas", async (req) => {
    const q = z
      .object({ origen: int.optional(), destino: int.optional(), marca_id: int.optional() })
      .parse(req.query ?? {});
    const rows = await query(
      `SELECT t.tarifa_id, t.terminal_origen_id AS origen_id, t.terminal_destino_id AS destino_id,
              m.marca_id, m.nombre AS marca, m.clase_servicio, t.precio_base,
              t.vigencia_inicio, t.vigencia_fin,
              (t.precio_base * 1.16)::numeric(10,2) AS precio_con_iva
         FROM tarifa t JOIN marca m ON m.marca_id = t.marca_id
        WHERE t.vigencia_inicio <= current_date AND t.vigencia_fin >= current_date
          AND ($1::int IS NULL OR t.terminal_origen_id = $1)
          AND ($2::int IS NULL OR t.terminal_destino_id = $2)
          AND ($3::int IS NULL OR t.marca_id = $3)
        ORDER BY t.terminal_origen_id, t.terminal_destino_id, t.precio_base`,
      [q.origen ?? null, q.destino ?? null, q.marca_id ?? null],
    );
    return { total: rows.length, data: rows };
  });

  app.get("/api/pares", async () => {
    const rows = await query(
      `SELECT o.origen_id, o.destino_id, o.origen, o.destino, count(*)::int AS corridas
         FROM vw_oferta o
        WHERE o.fecha_hora_salida > now() AND o.estado_corrida IN ('programada','abordando')
        GROUP BY 1,2,3,4
        ORDER BY corridas DESC
        LIMIT 60`,
    );
    return { total: rows.length, data: rows };
  });

  app.get("/api/marcas", async () => ({ data: await query(`SELECT * FROM marca ORDER BY nombre`) }));

  app.get("/api/categorias", async () => ({
    data: await query(`SELECT * FROM categoria_pasajero ORDER BY categoria_id`),
  }));

  app.get("/api/tipos-tarifa", async () => ({
    data: await query(`SELECT * FROM tipo_tarifa ORDER BY tipo_tarifa_id`),
  }));
}
