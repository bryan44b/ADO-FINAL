import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { query, one, withTransaction } from "../db.js";
import { HttpError } from "../errors.js";
import { config } from "../config.js";

const int = z.coerce.number().int().positive();

export default async function accountRoutes(app: FastifyInstance) {
  app.get("/api/clientes/:id/historial", async (req) => {
    const { id } = z.object({ id: int }).parse(req.params);
    const cliente = await one(
      `SELECT c.cliente_id, c.correo, c.numero_celular,
              (SELECT count(*) FROM carrito_reservacion r WHERE r.cliente_id=c.cliente_id) AS reservaciones,
              (SELECT count(*) FROM boleto b JOIN detalle_carrito dc ON dc.detalle_id=b.detalle_id
                 JOIN carrito_reservacion r ON r.reservacion_id=dc.reservacion_id
                WHERE r.cliente_id=c.cliente_id) AS boletos
         FROM cliente c WHERE c.cliente_id=$1`,
      [id],
    );
    if (!cliente) throw new HttpError(404, "CLIENTE_NO_EXISTE", "Cliente no encontrado");

    const reservas = await query(
      `SELECT r.reservacion_id, r.clave_reservacion, r.fecha_creacion, r.expira_en, r.total, r.estado, r.canal_venta,
              count(dc.detalle_id) AS pasajeros
         FROM carrito_reservacion r
         LEFT JOIN detalle_carrito dc ON dc.reservacion_id=r.reservacion_id
        WHERE r.cliente_id=$1
        GROUP BY r.reservacion_id
        ORDER BY r.fecha_creacion DESC LIMIT 50`,
      [id],
    );
    const boletos = await query(
      `SELECT b.boleto_id, b.estado, b.fecha_emision, dc.nombre_pasajero, dc.apellidos_pasajero, dc.precio,
              r.reservacion_id, r.clave_reservacion
         FROM boleto b
         JOIN detalle_carrito dc ON dc.detalle_id=b.detalle_id
         JOIN carrito_reservacion r ON r.reservacion_id=dc.reservacion_id
        WHERE r.cliente_id=$1 ORDER BY b.fecha_emision DESC LIMIT 100`,
      [id],
    );
    const pagos = await query(
      `SELECT p.pago_id, p.reservacion_id, p.metodo_pago, p.monto, p.referencia, p.fecha_hora, p.estado
         FROM pago p JOIN carrito_reservacion r ON r.reservacion_id=p.reservacion_id
        WHERE r.cliente_id=$1 ORDER BY p.fecha_hora DESC LIMIT 100`,
      [id],
    );
    return { cliente, reservaciones: reservas, boletos, pagos };
  });

  app.get("/api/monedero", async (req) => {
    const q = z.object({ cliente_id: int }).parse(req.query ?? {});
    const wallet = await one(
      `SELECT cu.cliente_id, sm.saldo_max_id, sm.saldo, sm.fecha_creacion, sm.fecha_vigencia,
              COALESCE(sum(dsm.monto) FILTER (WHERE dsm.tipo_movimiento='abono'),0) AS total_abonos,
              COALESCE(sum(dsm.monto) FILTER (WHERE dsm.tipo_movimiento='cargo'),0) AS total_cargos
         FROM saldo_max sm JOIN cuenta cu ON cu.cuenta_id=sm.cuenta_id
         LEFT JOIN detalle_saldo_max dsm ON dsm.saldo_max_id=sm.saldo_max_id
        WHERE cu.cliente_id=$1
        GROUP BY cu.cliente_id, sm.saldo_max_id, sm.saldo, sm.fecha_creacion, sm.fecha_vigencia`,
      [q.cliente_id],
    );
    if (!wallet) throw new HttpError(404, "SIN_MONEDERO", "El cliente no tiene monedero Saldo Max");
    const movimientos = await query(
      `SELECT detalle_saldo_id, tipo_movimiento, monto, fecha_hora, descripcion, cancelacion_id, pago_id
         FROM detalle_saldo_max WHERE saldo_max_id=$1 ORDER BY fecha_hora DESC LIMIT 100`,
      [wallet.saldo_max_id],
    );
    return { ...wallet, movimientos };
  });

  /**
   * Facturación SIMULADA. No timbra ante el SAT ni sustituye a un PAC autorizado.
   * El UUID generado es interno y se devuelve marcado como no fiscal.
   */
  app.post("/api/facturas", async (req, reply) => {
    if (!config.facturacionSimulada) {
      throw new HttpError(501, "PAC_NO_CONFIGURADO", "La emisión fiscal real requiere un PAC autorizado");
    }
    const body = z
      .object({
        cuenta_id: z.number().int().positive(),
        rfc: z.string().regex(/^[A-ZÑ&]{3,4}[0-9]{6}[A-Z0-9]{3}$/),
        razon_social: z.string().min(3).max(150),
        regimen_fiscal: z.string().regex(/^[0-9]{3}$/),
        uso_cfdi: z.string().min(2).max(5),
        codigo_postal: z.string().regex(/^[0-9]{5}$/),
        correo: z.string().email(),
        boletos: z.array(z.string().min(3)).min(1).max(50),
      })
      .parse(req.body);

    const res = await withTransaction(async (tx) => {
      const { rows: cuenta } = await tx.query(
        `SELECT cu.cuenta_id, cu.cliente_id FROM cuenta cu WHERE cu.cuenta_id=$1 FOR SHARE`,
        [body.cuenta_id],
      );
      if (!cuenta[0]) throw new HttpError(404, "CUENTA_NO_EXISTE", "Cuenta no encontrada");

      const { rows: bl } = await tx.query(
        `SELECT b.boleto_id, b.estado, b.folio_factura, dc.precio, r.cliente_id
           FROM boleto b
           JOIN detalle_carrito dc ON dc.detalle_id=b.detalle_id
           JOIN carrito_reservacion r ON r.reservacion_id=dc.reservacion_id
          WHERE b.boleto_id = ANY($1::text[])
          FOR UPDATE OF b`,
        [body.boletos],
      );
      if (bl.length !== body.boletos.length) {
        throw new HttpError(422, "BOLETO_INVALIDO", "Algún boleto no existe");
      }
      if (bl.some((b: any) => b.cliente_id !== cuenta[0].cliente_id)) {
        throw new HttpError(403, "BOLETO_AJENO", "Los boletos pertenecen a otro cliente");
      }
      if (bl.some((b: any) => b.folio_factura)) {
        throw new HttpError(409, "FACTURA_DUPLICADA", "Alguno de los boletos ya está facturado");
      }
      if (bl.some((b: any) => !["vigente", "usado"].includes(b.estado))) {
        throw new HttpError(409, "BOLETO_NO_FACTURABLE", "Solo se factura sobre boletos vigentes o usados");
      }

      const total = Math.round(bl.reduce((s: number, b: any) => s + Number(b.precio), 0) * 100) / 100;
      const subtotal = Math.round((total / 1.16) * 100) / 100;
      const impuestos = Math.round((total - subtotal) * 100) / 100;

      const { rows: contrib } = await tx.query(
        `INSERT INTO contribuyente (cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo)
         VALUES ($1,$2,$3,$4,$5,$6,$7)
         ON CONFLICT (cuenta_id, rfc) DO UPDATE
           SET razon_social=EXCLUDED.razon_social, regimen_fiscal=EXCLUDED.regimen_fiscal,
               uso_cfdi=EXCLUDED.uso_cfdi, codigo_postal=EXCLUDED.codigo_postal, correo=EXCLUDED.correo
         RETURNING contribuyente_id`,
        [body.cuenta_id, body.rfc, body.razon_social, body.regimen_fiscal, body.uso_cfdi, body.codigo_postal, body.correo],
      );

      const { rows: folioRows } = await tx.query(
        `SELECT 'FAC-' || lpad(nextval('ado_factura_seq')::text, 6, '0') AS folio`,
      );
      const folio = folioRows[0].folio;
      const uuid = crypto.randomUUID();

      await tx.query(
        `INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social,
                              regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, fecha, estatus)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,now(),'vigente')`,
        [folio, uuid, contrib[0].contribuyente_id, body.rfc, body.razon_social,
         body.regimen_fiscal, body.uso_cfdi, body.codigo_postal, subtotal, impuestos, total],
      );
      await tx.query(`UPDATE boleto SET folio_factura=$1 WHERE boleto_id = ANY($2::text[])`, [folio, body.boletos]);

      return {
        folio_factura: folio,
        uuid_simulado: uuid,
        timbrado: false,
        advertencia: "Comprobante SIMULADO con fines académicos. No es un CFDI válido ante el SAT.",
        subtotal, impuestos, total,
        boletos: body.boletos,
      };
    });
    reply.code(201);
    return res;
  });

  app.get("/api/facturas/:folio", async (req) => {
    const { folio } = z.object({ folio: z.string().min(3).max(20) }).parse(req.params);
    const factura = await one(`SELECT * FROM factura WHERE folio_factura=$1`, [folio]);
    if (!factura) throw new HttpError(404, "FACTURA_NO_EXISTE", "Factura no encontrada");
    const boletos = await query(
      `SELECT boleto_id, estado, fecha_emision FROM boleto WHERE folio_factura=$1 ORDER BY boleto_id`,
      [folio],
    );
    return { ...factura, boletos, timbrado: false };
  });
}
