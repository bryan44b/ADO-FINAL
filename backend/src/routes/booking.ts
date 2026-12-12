import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { query, one } from "../db.js";
import { crearReservacion, registrarPago, cancelarBoleto } from "../services/booking.js";
import { HttpError } from "../errors.js";

const pasajero = z.object({
  nombre: z.string().min(1).max(60),
  apellidos: z.string().min(1).max(100),
  tipo_tarifa_id: z.number().int().positive(),
  categoria_id: z.number().int().positive(),
  asiento_id: z.number().int().positive().nullable().optional(),
  seguro: z.boolean().optional(),
});

export default async function bookingRoutes(app: FastifyInstance) {
  app.post("/api/reservaciones", async (req, reply) => {
    const body = z
      .object({
        cliente_id: z.number().int().positive(),
        corrida_id: z.number().int().positive(),
        origen_id: z.number().int().positive(),
        destino_id: z.number().int().positive(),
        canal_venta: z.enum(["taquilla", "web", "app"]).optional(),
        pasajeros: z.array(pasajero).min(1).max(10),
      })
      .parse(req.body);
    const res = await crearReservacion(body);
    reply.code(201);
    return res;
  });

  app.get("/api/reservaciones/:id", async (req) => {
    const { id } = z.object({ id: z.coerce.number().int().positive() }).parse(req.params);
    const reserva = await one(
      `SELECT reservacion_id, cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta
         FROM carrito_reservacion WHERE reservacion_id = $1`,
      [id],
    );
    if (!reserva) throw new HttpError(404, "RESERVACION_NO_EXISTE", "Reservación no encontrada");
    const detalles = await query(
      `SELECT dc.detalle_id, dc.nombre_pasajero, dc.apellidos_pasajero, dc.precio, dc.estado,
              dc.tipo_tarifa_id, dc.categoria_id,
              (SELECT string_agg(a.numero_asiento, ',' ORDER BY a.numero_asiento)
                 FROM detalle_disponibilidad dd
                 JOIN disponibilidad d ON d.disponibilidad_id = dd.disponibilidad_id
                 JOIN asiento a ON a.asiento_id = d.asiento_id
                WHERE dd.detalle_id = dc.detalle_id) AS asientos
         FROM detalle_carrito dc WHERE dc.reservacion_id = $1 ORDER BY dc.detalle_id`,
      [id],
    );
    const pagos = await query(
      `SELECT pago_id, metodo_pago, monto, referencia, fecha_hora, estado FROM pago WHERE reservacion_id=$1 ORDER BY pago_id`,
      [id],
    );
    return { ...reserva, detalles, pagos };
  });

  app.post("/api/pagos", async (req) => {
    const body = z
      .object({
        reservacion_id: z.number().int().positive(),
        metodo_pago: z.enum(["efectivo", "tarjeta_credito", "tarjeta_debito", "saldo_max", "transferencia"]),
        referencia: z.string().min(3).max(50),
        monto: z.number().positive().optional(),
      })
      .parse(req.body);
    return registrarPago(body);
  });

  app.get("/api/boletos/:id", async (req) => {
    const { id } = z.object({ id: z.string().min(3).max(20) }).parse(req.params);
    const boleto = await one(
      `SELECT b.boleto_id, b.estado, b.fecha_emision, b.folio_factura,
              dc.detalle_id, dc.nombre_pasajero, dc.apellidos_pasajero, dc.precio, dc.seguro,
              tt.nombre AS tipo_tarifa, cat.nombre AS categoria,
              cr.reservacion_id, cr.clave_reservacion, cr.canal_venta,
              c.corrida_id, c.fecha_hora_salida, r.nombre AS ruta,
              m.nombre AS marca, m.clase_servicio, au.matricula,
              (SELECT min(t_o.nombre) FROM detalle_disponibilidad dd
                 JOIN disponibilidad d ON d.disponibilidad_id=dd.disponibilidad_id
                 JOIN tramo t ON t.tramo_id=d.tramo_id
                 JOIN terminal t_o ON t_o.terminal_id=t.terminal_origen_id
                WHERE dd.detalle_id=dc.detalle_id) AS origen,
              (SELECT max(t_d.nombre) FROM detalle_disponibilidad dd
                 JOIN disponibilidad d ON d.disponibilidad_id=dd.disponibilidad_id
                 JOIN tramo t ON t.tramo_id=d.tramo_id
                 JOIN terminal t_d ON t_d.terminal_id=t.terminal_destino_id
                WHERE dd.detalle_id=dc.detalle_id) AS destino,
              (SELECT string_agg(a2.numero_asiento, ',' ORDER BY a2.numero_asiento)
                 FROM detalle_disponibilidad dd
                 JOIN disponibilidad d ON d.disponibilidad_id=dd.disponibilidad_id
                 JOIN asiento a2 ON a2.asiento_id=d.asiento_id
                WHERE dd.detalle_id=dc.detalle_id) AS asientos
         FROM boleto b
         JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
         JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
         JOIN tipo_tarifa tt ON tt.tipo_tarifa_id = dc.tipo_tarifa_id
         JOIN categoria_pasajero cat ON cat.categoria_id = dc.categoria_id
         LEFT JOIN LATERAL (
              SELECT c2.corrida_id, c2.fecha_hora_salida, c2.ruta_id, c2.autobus_id
                FROM detalle_disponibilidad dd
                JOIN disponibilidad d ON d.disponibilidad_id = dd.disponibilidad_id
                JOIN asiento a ON a.asiento_id = d.asiento_id
                JOIN corrida c2 ON c2.corrida_id = a.corrida_id
               WHERE dd.detalle_id = dc.detalle_id LIMIT 1) c ON true
         LEFT JOIN ruta r ON r.ruta_id = c.ruta_id
         LEFT JOIN autobus au ON au.autobus_id = c.autobus_id
         LEFT JOIN marca m ON m.marca_id = au.marca_id
        WHERE b.boleto_id = $1`,
      [id],
    );
    if (!boleto) throw new HttpError(404, "BOLETO_NO_EXISTE", "Boleto no encontrado");
    const cancelacion = await one(
      `SELECT cancelacion_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso
         FROM cancelacion WHERE boleto_id = $1`,
      [id],
    );
    return { ...boleto, cancelacion };
  });

  app.post("/api/cancelaciones", async (req, reply) => {
    const body = z
      .object({
        boleto_id: z.string().min(3).max(20),
        motivo: z.string().max(500).optional(),
        abonar_monedero: z.boolean().default(true),
      })
      .parse(req.body);
    const res = await cancelarBoleto(body);
    reply.code(201);
    return res;
  });

  app.get("/api/boletos", async (req) => {
    const q = z
      .object({
        estado: z.enum(["vigente", "usado", "cancelado", "cambiado"]).optional(),
        limite: z.coerce.number().int().min(1).max(200).default(50),
        offset: z.coerce.number().int().min(0).default(0),
      })
      .parse(req.query ?? {});
    const rows = await query(
      `SELECT b.boleto_id, b.estado, b.fecha_emision, dc.nombre_pasajero, dc.apellidos_pasajero,
              dc.precio, cr.reservacion_id, cr.clave_reservacion
         FROM boleto b
         JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
         JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
        WHERE ($1::text IS NULL OR b.estado = $1)
        ORDER BY b.fecha_emision DESC, b.boleto_id DESC
        LIMIT $2 OFFSET $3`,
      [q.estado ?? null, q.limite, q.offset],
    );
    return { total: rows.length, data: rows };
  });
}
