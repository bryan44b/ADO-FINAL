import { withTransaction, query, one, type Tx } from "../db.js";
import { config } from "../config.js";
import { HttpError } from "../errors.js";

export type PasajeroInput = {
  nombre: string;
  apellidos: string;
  tipo_tarifa_id: number;
  categoria_id: number;
  asiento_id?: number | null;
  seguro?: boolean;
};

export type ReservaInput = {
  cliente_id: number;
  corrida_id: number;
  origen_id: number;
  destino_id: number;
  canal_venta?: "taquilla" | "web" | "app";
  pasajeros: PasajeroInput[];
};

const money = (v: unknown): number => Math.round(Number(v) * 100) / 100;

/** Devuelve los tramos que ocupa un viaje origen→destino dentro de una ruta. */
export async function resolverSegmentos(corridaId: number, origenId: number, destinoId: number) {
  const corrida = await one<{ ruta_id: number; marca_id: number; fecha_hora_salida: string; estado: string }>(
    `SELECT c.ruta_id, a.marca_id, c.fecha_hora_salida, c.estado
       FROM corrida c JOIN autobus a ON a.autobus_id = c.autobus_id
      WHERE c.corrida_id = $1`,
    [corridaId],
  );
  if (!corrida) throw new HttpError(404, "CORRIDA_NO_EXISTE", "La corrida no existe");

  const seg = await one<{ sec_ini: number | null; sec_fin: number | null }>(
    `SELECT min(secuencia) FILTER (WHERE terminal_origen_id = $2) AS sec_ini,
            max(secuencia) FILTER (WHERE terminal_destino_id = $3) AS sec_fin
       FROM tramo WHERE ruta_id = $1`,
    [corrida.ruta_id, origenId, destinoId],
  );
  if (!seg?.sec_ini || !seg?.sec_fin) {
    throw new HttpError(422, "RUTA_INVALIDA", "El origen/destino no pertenece a la ruta de la corrida");
  }
  if (seg.sec_ini > seg.sec_fin) {
    throw new HttpError(422, "RUTA_INVALIDA", "El destino es anterior al origen en la ruta");
  }

  const tramos = await query<{ tramo_id: number; secuencia: number }>(
    `SELECT tramo_id, secuencia FROM tramo
      WHERE ruta_id = $1 AND secuencia BETWEEN $2 AND $3 ORDER BY secuencia`,
    [corrida.ruta_id, seg.sec_ini, seg.sec_fin],
  );
  return { corrida, tramos, secIni: seg.sec_ini, secFin: seg.sec_fin };
}

/** Tarifa vigente para el par origen/destino y la marca de la unidad. Se conserva el precio en el detalle. */
async function tarifaVigente(tx: Tx, origenId: number, destinoId: number, marcaId: number, fecha: Date) {
  const { rows } = await tx.query(
    `SELECT tarifa_id, precio_base
       FROM tarifa
      WHERE terminal_origen_id = $1 AND terminal_destino_id = $2 AND marca_id = $3
        AND $4::date BETWEEN vigencia_inicio AND vigencia_fin
      ORDER BY vigencia_inicio DESC
      LIMIT 1
      FOR SHARE`,
    [origenId, destinoId, marcaId, fecha],
  );
  return rows[0] as { tarifa_id: number; precio_base: string } | undefined;
}

export function calcularPrecio(precioBase: number, descuentoTipo: number, descuentoCategoria: number): number {
  const precio = precioBase * (1 - descuentoTipo / 100) * (1 - descuentoCategoria / 100);
  return Math.round(precio * 100) / 100;
}

/** Mapa público de asientos para una corrida y un trayecto. */
export async function asientosDeCorrida(corridaId: number, origenId: number, destinoId: number) {
  const { tramos } = await resolverSegmentos(corridaId, origenId, destinoId);
  const ids = tramos.map((t) => t.tramo_id);
  const rows = await query<{
    asiento_id: number;
    numero_asiento: string;
    libre: boolean;
    estado: string;
    bloqueo_expira: string | null;
  }>(
    `SELECT s.asiento_id, s.numero_asiento,
            bool_and(d.estado = 'libre' OR (d.estado = 'bloqueado' AND d.bloqueo_expira < now())) AS libre,
            CASE
              WHEN bool_or(d.estado = 'vendido') THEN 'vendido'
              WHEN bool_or(d.estado = 'bloqueado' AND d.bloqueo_expira >= now()) THEN 'bloqueado'
              ELSE 'libre' END AS estado,
            max(d.bloqueo_expira) FILTER (WHERE d.estado = 'bloqueado') AS bloqueo_expira
       FROM asiento s
       JOIN disponibilidad d ON d.asiento_id = s.asiento_id AND d.tramo_id = ANY($2::int[])
      WHERE s.corrida_id = $1
      GROUP BY s.asiento_id, s.numero_asiento
     HAVING count(d.*) = $3
      ORDER BY NULLIF(regexp_replace(s.numero_asiento, '\\D', '', 'g'), '')::int NULLS LAST, s.numero_asiento`,
    [corridaId, ids, ids.length],
  );
  return { tramos: ids, asientos: rows };
}

/** Reserva atómica: bloquea asientos, congela tarifa y crea carrito + detalles. */
export async function crearReservacion(input: ReservaInput) {
  if (!input.pasajeros?.length) throw new HttpError(422, "SIN_PASAJEROS", "La reservación requiere al menos un pasajero");

  return withTransaction(async (tx) => {
    const { corrida, tramos } = await resolverSegmentos(input.corrida_id, input.origen_id, input.destino_id);
    if (["cancelada", "finalizada"].includes(corrida.estado)) {
      throw new HttpError(409, "CORRIDA_NO_DISPONIBLE", "La corrida ya no admite venta");
    }
    if (new Date(corrida.fecha_hora_salida).getTime() <= Date.now()) {
      throw new HttpError(409, "CORRIDA_VENCIDA", "La corrida ya salió");
    }

    // Categorías y tipos de tarifa reales (no se confía en el cliente para precios).
    const catIds = [...new Set(input.pasajeros.map((p) => p.categoria_id))];
    const tipoIds = [...new Set(input.pasajeros.map((p) => p.tipo_tarifa_id))];
    const { rows: cats } = await tx.query(
      `SELECT categoria_id, porcentaje_descuento, ocupa_asiento FROM categoria_pasajero WHERE categoria_id = ANY($1::int[])`,
      [catIds],
    );
    const { rows: tipos } = await tx.query(
      `SELECT tipo_tarifa_id, porcentaje_descuento, cancelable FROM tipo_tarifa WHERE tipo_tarifa_id = ANY($1::int[])`,
      [tipoIds],
    );
    const catMap = new Map(cats.map((c: any) => [c.categoria_id, c]));
    const tipoMap = new Map(tipos.map((t: any) => [t.tipo_tarifa_id, t]));
    if (catMap.size !== catIds.length) throw new HttpError(422, "CATEGORIA_INVALIDA", "Categoría de pasajero inexistente");
    if (tipoMap.size !== tipoIds.length) throw new HttpError(422, "TIPO_TARIFA_INVALIDO", "Tipo de tarifa inexistente");

    const tarifa = await tarifaVigente(tx, input.origen_id, input.destino_id, corrida.marca_id, new Date(corrida.fecha_hora_salida));
    if (!tarifa) throw new HttpError(422, "TARIFA_INEXISTENTE", "No hay tarifa vigente para ese trayecto y marca");

    const conAsiento = input.pasajeros.filter((p) => catMap.get(p.categoria_id).ocupa_asiento);
    const asientosSolicitados = conAsiento.map((p) => p.asiento_id).filter((v): v is number => Number.isInteger(v));
    if (asientosSolicitados.length !== conAsiento.length) {
      throw new HttpError(422, "ASIENTO_REQUERIDO", "Todos los pasajeros que ocupan asiento deben elegir uno");
    }
    if (new Set(asientosSolicitados).size !== asientosSolicitados.length) {
      throw new HttpError(422, "ASIENTO_DUPLICADO", "Un asiento no puede asignarse a dos pasajeros");
    }

    const tramoIds = tramos.map((t) => t.tramo_id);
    // Bloqueo determinista por disponibilidad_id para evitar deadlocks entre compradores concurrentes.
    const { rows: disp } = await tx.query(
      `SELECT d.disponibilidad_id, d.estado, d.bloqueo_expira, d.asiento_id
         FROM disponibilidad d
         JOIN asiento s ON s.asiento_id = d.asiento_id
        WHERE s.corrida_id = $1 AND d.asiento_id = ANY($2::int[]) AND d.tramo_id = ANY($3::int[])
        ORDER BY d.disponibilidad_id
        FOR UPDATE OF d`,
      [input.corrida_id, asientosSolicitados, tramoIds],
    );
    const esperadas = asientosSolicitados.length * tramoIds.length;
    if (disp.length !== esperadas) {
      throw new HttpError(409, "ASIENTO_INCOMPLETO", "La malla de disponibilidad no cubre todos los tramos del trayecto");
    }
    const ocupados = disp.filter(
      (d: any) => d.estado === "vendido" || (d.estado === "bloqueado" && new Date(d.bloqueo_expira).getTime() >= Date.now()),
    );
    if (ocupados.length) {
      throw new HttpError(409, "ASIENTO_OCUPADO", "Uno o más asientos ya no están disponibles", { asientos: [...new Set(ocupados.map((o: any) => o.asiento_id))] });
    }

    const expira = new Date(Date.now() + config.reservationMinutes * 60_000);
    const clave = Array.from({ length: 10 }, () => "0123456789ABCDEF"[Math.floor(Math.random() * 16)]).join("");

    let total = 0;
    const precios = input.pasajeros.map((p) => {
      const precio = calcularPrecio(
        Number(tarifa.precio_base),
        Number(tipoMap.get(p.tipo_tarifa_id).porcentaje_descuento),
        Number(catMap.get(p.categoria_id).porcentaje_descuento),
      );
      total += precio;
      return precio;
    });
    total = Math.round(total * 100) / 100;

    const { rows: carrito } = await tx.query(
      `INSERT INTO carrito_reservacion
         (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
       VALUES ($1,$2,now(),$3,$4,'pendiente',$5)
       RETURNING reservacion_id, clave_reservacion, expira_en, total`,
      [input.cliente_id, clave, expira, total, input.canal_venta ?? "web"],
    );
    const reservacionId = carrito[0].reservacion_id;

    const detalles: Array<{ detalle_id: number; precio: number; asiento_id: number | null }> = [];
    for (let i = 0; i < input.pasajeros.length; i++) {
      const p = input.pasajeros[i];
      const { rows: det } = await tx.query(
        `INSERT INTO detalle_carrito
           (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id,
            nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,'pendiente')
         RETURNING detalle_id, precio`,
        [reservacionId, tarifa.tarifa_id, p.tipo_tarifa_id, p.categoria_id, p.nombre, p.apellidos, precios[i], p.seguro ?? false],
      );
      const detalleId = det[0].detalle_id;
      detalles.push({ detalle_id: detalleId, precio: precios[i], asiento_id: p.asiento_id ?? null });

      if (p.asiento_id) {
        await tx.query(
          `INSERT INTO detalle_disponibilidad (detalle_id, disponibilidad_id)
           SELECT $1, d.disponibilidad_id
             FROM disponibilidad d JOIN asiento s ON s.asiento_id = d.asiento_id
            WHERE s.corrida_id = $2 AND d.asiento_id = $3 AND d.tramo_id = ANY($4::int[])`,
          [detalleId, input.corrida_id, p.asiento_id, tramoIds],
        );
        await tx.query(
          `UPDATE disponibilidad d SET estado='bloqueado', bloqueo_expira=$4
             FROM asiento s
            WHERE s.asiento_id = d.asiento_id AND s.corrida_id=$1 AND d.asiento_id=$2
              AND d.tramo_id = ANY($3::int[])`,
          [input.corrida_id, p.asiento_id, tramoIds, expira],
        );
      }
    }

    return {
      reservacion_id: reservacionId,
      clave_reservacion: carrito[0].clave_reservacion,
      expira_en: carrito[0].expira_en,
      total: money(carrito[0].total),
      tarifa_id: tarifa.tarifa_id,
      tramos: tramoIds,
      detalles,
      estado: "pendiente",
    };
  });
}

/** Pago idempotente: la referencia actúa como clave de idempotencia por reservación. */
export async function registrarPago(input: {
  reservacion_id: number;
  metodo_pago: "efectivo" | "tarjeta_credito" | "tarjeta_debito" | "saldo_max" | "transferencia";
  referencia: string;
  monto?: number;
}) {
  return withTransaction(async (tx) => {
    // 1) Idempotencia: mismo pago ya aprobado para la reservación.
    const { rows: prev } = await tx.query(
      `SELECT p.pago_id, p.monto, p.estado, p.referencia
         FROM pago p
        WHERE p.reservacion_id = $1 AND p.referencia = $2 AND p.estado <> 'rechazado'
        FOR UPDATE`,
      [input.reservacion_id, input.referencia],
    );
    if (prev.length) {
      const boletos = await tx.query(
        `SELECT b.boleto_id, b.estado FROM boleto b
           JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
          WHERE dc.reservacion_id = $1 ORDER BY b.boleto_id`,
        [input.reservacion_id],
      );
      return { idempotente: true, pago: prev[0], boletos: boletos.rows };
    }

    // 2) Bloqueo del carrito y validación de vigencia.
    const { rows: cRows } = await tx.query(
      `SELECT reservacion_id, cliente_id, total, estado, expira_en
         FROM carrito_reservacion WHERE reservacion_id = $1 FOR UPDATE`,
      [input.reservacion_id],
    );
    const carrito = cRows[0];
    if (!carrito) throw new HttpError(404, "RESERVACION_NO_EXISTE", "La reservación no existe");
    if (carrito.estado === "pagado") throw new HttpError(409, "RESERVACION_PAGADA", "La reservación ya fue pagada");
    if (carrito.estado !== "pendiente") throw new HttpError(409, "RESERVACION_CERRADA", `La reservación está ${carrito.estado}`);
    if (new Date(carrito.expira_en).getTime() < Date.now()) {
      await tx.query(`UPDATE disponibilidad d SET estado='libre', bloqueo_expira=NULL
                        FROM detalle_disponibilidad dd
                        JOIN detalle_carrito dc ON dc.detalle_id = dd.detalle_id
                       WHERE dd.disponibilidad_id = d.disponibilidad_id AND dc.reservacion_id = $1 AND d.estado='bloqueado'`,
        [input.reservacion_id]);
      await tx.query(`UPDATE carrito_reservacion SET estado='expirado' WHERE reservacion_id=$1`, [input.reservacion_id]);
      throw new HttpError(409, "RESERVACION_EXPIRADA", "La reservación expiró; el asiento fue liberado");
    }

    const monto = money(input.monto ?? carrito.total);
    if (monto <= 0) throw new HttpError(422, "MONTO_INVALIDO", "El monto debe ser mayor a cero");
    if (Math.abs(monto - Number(carrito.total)) > 0.009) {
      throw new HttpError(422, "MONTO_NO_COINCIDE", "El monto no coincide con el total de la reservación");
    }

    // 3) Monedero: cargo con bloqueo de saldo (sin sobregiro).
    if (input.metodo_pago === "saldo_max") {
      const { rows: sRows } = await tx.query(
        `SELECT sm.saldo_max_id, sm.saldo, sm.fecha_vigencia
           FROM saldo_max sm JOIN cuenta cu ON cu.cuenta_id = sm.cuenta_id
          WHERE cu.cliente_id = $1 FOR UPDATE OF sm`,
        [carrito.cliente_id],
      );
      const saldo = sRows[0];
      if (!saldo) throw new HttpError(422, "SIN_MONEDERO", "El cliente no tiene monedero Saldo Max");
      if (new Date(saldo.fecha_vigencia) < new Date()) throw new HttpError(409, "MONEDERO_VENCIDO", "El monedero está vencido");
      if (Number(saldo.saldo) < monto) throw new HttpError(409, "SALDO_INSUFICIENTE", "Saldo insuficiente en el monedero");

      const { rows: pago } = await tx.query(
        `INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, estado)
         VALUES ($1,'saldo_max',$2,$3,'aprobado') RETURNING pago_id`,
        [input.reservacion_id, monto, input.referencia],
      );
      await tx.query(
        `INSERT INTO detalle_saldo_max (saldo_max_id, pago_id, tipo_movimiento, monto, descripcion)
         VALUES ($1,$2,'cargo',$3,$4)`,
        [saldo.saldo_max_id, pago[0].pago_id, monto, `Cargo por reservación ${input.reservacion_id}`],
      );
      await tx.query(`UPDATE saldo_max SET saldo = saldo - $2 WHERE saldo_max_id = $1`, [saldo.saldo_max_id, monto]);
      return finalizarPago(tx, input.reservacion_id, pago[0].pago_id, monto);
    }

    const { rows: pago } = await tx.query(
      `INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, estado)
       VALUES ($1,$2,$3,$4,'aprobado') RETURNING pago_id`,
      [input.reservacion_id, input.metodo_pago, monto, input.referencia],
    );
    return finalizarPago(tx, input.reservacion_id, pago[0].pago_id, monto);
  });
}

async function finalizarPago(tx: Tx, reservacionId: number, pagoId: number, monto: number) {
  // Ocupación definitiva.
  await tx.query(
    `UPDATE disponibilidad d SET estado='vendido', bloqueo_expira=NULL
       FROM detalle_disponibilidad dd
       JOIN detalle_carrito dc ON dc.detalle_id = dd.detalle_id
      WHERE dd.disponibilidad_id = d.disponibilidad_id AND dc.reservacion_id = $1`,
    [reservacionId],
  );
  await tx.query(`UPDATE detalle_carrito SET estado='pagado' WHERE reservacion_id=$1`, [reservacionId]);

  const { rows: pendientes } = await tx.query(
    `SELECT dc.detalle_id, dc.precio FROM detalle_carrito dc
       LEFT JOIN boleto b ON b.detalle_id = dc.detalle_id
      WHERE dc.reservacion_id = $1 AND b.boleto_id IS NULL`,
    [reservacionId],
  );
  const emitidos: string[] = [];
  for (const d of pendientes) {
    const { rows: idRows } = await tx.query(
      `SELECT 'BOL-' || to_char(now(),'YYYY') || lpad(nextval('ado_boleto_seq')::text, 7, '0') AS boleto_id`,
    );
    const boletoId = idRows[0].boleto_id;
    await tx.query(
      `INSERT INTO boleto (boleto_id, detalle_id, estado, fecha_emision) VALUES ($1,$2,'vigente',now())`,
      [boletoId, d.detalle_id],
    );
    emitidos.push(boletoId);
  }
  await tx.query(`UPDATE carrito_reservacion SET estado='pagado' WHERE reservacion_id=$1`, [reservacionId]);
  const { rows: tot } = await tx.query(
    `SELECT COALESCE(sum(precio),0) AS total FROM detalle_carrito WHERE reservacion_id=$1 AND estado='pagado'`,
    [reservacionId],
  );
  await tx.query(`UPDATE carrito_reservacion SET total=$2 WHERE reservacion_id=$1`, [reservacionId, tot[0].total]);

  return { idempotente: false, pago_id: pagoId, monto, boletos: emitidos, total: money(tot[0].total) };
}

/** Cancelación con reembolso al monedero; restricciones únicas impiden doble reembolso. */
export async function cancelarBoleto(input: { boleto_id: string; motivo?: string; abonar_monedero?: boolean }) {
  return withTransaction(async (tx) => {
    const { rows: rows } = await tx.query(
      `SELECT b.boleto_id, b.estado, dc.detalle_id, dc.precio, dc.tipo_tarifa_id,
              tt.cancelable, tt.min_limite_cambio, c.corrida_id, c.fecha_hora_salida,
              r.cliente_id
         FROM boleto b
         JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
         JOIN carrito_reservacion r ON r.reservacion_id = dc.reservacion_id
         JOIN tipo_tarifa tt ON tt.tipo_tarifa_id = dc.tipo_tarifa_id
         LEFT JOIN LATERAL (
              SELECT c2.corrida_id, c2.fecha_hora_salida
                FROM detalle_disponibilidad dd
                JOIN disponibilidad d ON d.disponibilidad_id = dd.disponibilidad_id
                JOIN asiento a ON a.asiento_id = d.asiento_id
                JOIN corrida c2 ON c2.corrida_id = a.corrida_id
               WHERE dd.detalle_id = dc.detalle_id
               LIMIT 1) c ON true
         WHERE b.boleto_id = $1
         FOR UPDATE OF b`,
      [input.boleto_id],
    );
    const b = rows[0];
    if (!b) throw new HttpError(404, "BOLETO_NO_EXISTE", "El boleto no existe");
    if (b.estado !== "vigente") throw new HttpError(409, "BOLETO_NO_CANCELABLE", `El boleto está ${b.estado}`);
    if (!b.cancelable) throw new HttpError(409, "TARIFA_NO_CANCELABLE", "La tarifa adquirida no permite cancelación");

    const minutos = (new Date(b.fecha_hora_salida).getTime() - Date.now()) / 60_000;
    if (minutos < Number(b.min_limite_cambio)) {
      throw new HttpError(409, "FUERA_DE_PLAZO", `Solo se puede cancelar hasta ${b.min_limite_cambio} minutos antes de la salida`);
    }

    const reembolso = money(b.precio);
    const { rows: cancel } = await tx.query(
      `INSERT INTO cancelacion (boleto_id, motivo, monto_reembolso, estado_reembolso)
       VALUES ($1,$2,$3,'pendiente') RETURNING cancelacion_id, monto_reembolso`,
      [input.boleto_id, input.motivo ?? "Cancelación solicitada por el cliente", reembolso],
    );

    let abonado = false;
    if (input.abonar_monedero) {
      const { rows: sRows } = await tx.query(
        `SELECT sm.saldo_max_id FROM saldo_max sm
           JOIN cuenta cu ON cu.cuenta_id = sm.cuenta_id
          WHERE cu.cliente_id = $1 FOR UPDATE OF sm`,
        [b.cliente_id],
      );
      if (!sRows[0]) throw new HttpError(422, "SIN_MONEDERO", "El cliente no tiene monedero para recibir el abono");
      await tx.query(
        `INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, tipo_movimiento, monto, descripcion)
         VALUES ($1,$2,'abono',$3,$4)`,
        [cancel[0].cancelacion_id, sRows[0].saldo_max_id, reembolso, `Reembolso boleto ${input.boleto_id}`],
      );
      await tx.query(`UPDATE saldo_max SET saldo = saldo + $2 WHERE saldo_max_id = $1`, [sRows[0].saldo_max_id, reembolso]);
      await tx.query(`UPDATE cancelacion SET estado_reembolso='abonado' WHERE cancelacion_id=$1`, [cancel[0].cancelacion_id]);
      abonado = true;
    }

    await tx.query(`UPDATE boleto SET estado='cancelado' WHERE boleto_id=$1`, [input.boleto_id]);
    await tx.query(`UPDATE detalle_carrito SET estado='cancelado' WHERE detalle_id=$1`, [b.detalle_id]);

    // Liberar el asiento solo en los tramos que ya no ocupa nadie más.
    await tx.query(
      `UPDATE disponibilidad d SET estado='libre', bloqueo_expira=NULL
        WHERE d.disponibilidad_id IN (SELECT disponibilidad_id FROM detalle_disponibilidad WHERE detalle_id=$1)
          AND NOT EXISTS (
            SELECT 1 FROM detalle_disponibilidad dd2
              JOIN detalle_carrito dc2 ON dc2.detalle_id = dd2.detalle_id
             WHERE dd2.disponibilidad_id = d.disponibilidad_id
               AND dd2.detalle_id <> $1 AND dc2.estado = 'pagado')`,
      [b.detalle_id],
    );

    const { rows: restantes } = await tx.query(
      `SELECT count(*)::int AS n FROM detalle_carrito WHERE reservacion_id = (
         SELECT reservacion_id FROM detalle_carrito WHERE detalle_id=$1) AND estado <> 'cancelado'`,
      [b.detalle_id],
    );
    if (restantes[0].n === 0) {
      await tx.query(
        `UPDATE carrito_reservacion SET estado='cancelado'
          WHERE reservacion_id = (SELECT reservacion_id FROM detalle_carrito WHERE detalle_id=$1)`,
        [b.detalle_id],
      );
    }

    return {
      cancelacion_id: cancel[0].cancelacion_id,
      boleto_id: input.boleto_id,
      monto_reembolso: reembolso,
      estado_reembolso: abonado ? "abonado" : "pendiente",
      boleto_estado: "cancelado",
    };
  });
}
