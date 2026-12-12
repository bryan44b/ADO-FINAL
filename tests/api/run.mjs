#!/usr/bin/env node
/**
 * Pruebas HTTP reales contra la API de ADO-FINAL.
 * Requiere que la API apunte a ado_final_test (nunca a producción).
 *
 * Uso: node tests/api/run.mjs [baseUrl]
 * Salida: evidencia/local/test_report.json + resumen en consola.
 */
import { writeFileSync, mkdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, "..", "..");
const BASE = process.argv[2] ?? process.env.ADO_API_URL ?? "http://127.0.0.1:8091";
const OUT = join(ROOT, "evidencia", "local");
mkdirSync(OUT, { recursive: true });

const results = [];
let seq = 0;

async function api(method, path, body, headers = {}) {
  const started = performance.now();
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: { "content-type": "application/json", ...headers },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let json;
  try { json = JSON.parse(text); } catch { json = text; }
  return { status: res.status, body: json, ms: Math.round((performance.now() - started) * 100) / 100 };
}

function record({ id, module, scenario, input, expected, obtained, sqlstate, ms, status }) {
  seq += 1;
  results.push({
    id: id ?? `TC-${String(seq).padStart(3, "0")}`,
    module, scenario, input, expected, obtained, sqlstate: sqlstate ?? null,
    ms: ms ?? null, status, evidence: `${BASE}`,
  });
  const icon = { PASS: "✅", FAIL: "❌", BLOCKED: "⚠️", "NOT RUN": "⏭️" }[status] ?? "?";
  console.log(`${icon} ${id ?? results.at(-1).id} ${scenario} ${status === "FAIL" ? `→ ${JSON.stringify(obtained).slice(0, 180)}` : ""}`);
}

async function expect({ id, module, scenario, input, expected, fn, expectStatus, check }) {
  try {
    const res = await fn();
    const okStatus = expectStatus ? res.status === expectStatus : res.status < 400;
    const okCheck = check ? check(res) : true;
    record({
      id, module, scenario, input,
      expected: `${expectStatus ?? "<400"}${check ? " + validación" : ""}`,
      obtained: { status: res.status, body: res.body },
      ms: res.ms,
      status: okStatus && okCheck ? "PASS" : "FAIL",
    });
    return res;
  } catch (error) {
    record({ id, module, scenario, input, expected, obtained: String(error), status: "FAIL" });
    return null;
  }
}

const money = (n) => Number(n);

/* --------------------------- Utilidades --------------------------- */
async function pickCorrida() {
  const pares = [
    [159, 147], [147, 159], [1, 84], [84, 1], [146, 155], [10, 53],
  ];
  for (const [o, d] of pares) {
    const r = await api("GET", `/api/corridas?origen=${o}&destino=${d}&limite=5`);
    if (r.status === 200 && r.body.data?.length) return { origen: o, destino: d, corrida: r.body.data[0] };
  }
  throw new Error("No hay corridas futuras disponibles para las pruebas");
}

async function freeSeat(corridaId, origen, destino) {
  const r = await api("GET", `/api/corridas/${corridaId}/asientos?origen=${origen}&destino=${destino}`);
  const libre = r.body.asientos?.find((a) => a.libre);
  if (!libre) throw new Error("Sin asientos libres");
  return libre.asiento_id;
}

async function crearCliente() {
  // El alta de clientes no está expuesta por API; se usa la base de pruebas ya poblada.
  const r = await api("GET", "/api/tablas/cliente?limite=5");
  const c = r.body.data?.find((x) => x.cliente_id > 0);
  if (!c) throw new Error("No hay clientes en la base de pruebas");
  return c.cliente_id;
}

const main = async () => {
  console.log(`\nADO-FINAL · pruebas HTTP contra ${BASE}\n${"─".repeat(60)}`);
  const salud = await expect({
    id: "TC-001", module: "API", scenario: "Healthcheck responde 200 y base arriba",
    input: "GET /api/health", expected: "200 {status:ok}",
    fn: () => api("GET", "/api/health"), expectStatus: 200,
    check: (r) => r.body.status === "ok" && r.body.db === "up",
  });

  await expect({
    id: "TC-002", module: "Catálogo", scenario: "Listado de terminales con jerarquía estado/ciudad",
    input: "GET /api/terminales", expected: "200 y total > 0",
    fn: () => api("GET", "/api/terminales"), expectStatus: 200,
    check: (r) => r.body.total > 0 && r.body.data[0].estado,
  });

  const ctx = await pickCorrida();
  const { origen, destino, corrida } = ctx;

  await expect({
    id: "TC-003", module: "Catálogo", scenario: "Búsqueda de corridas por origen/destino con asientos libres",
    input: `${origen}→${destino}`, expected: "200 con datos",
    fn: () => api("GET", `/api/corridas?origen=${origen}&destino=${destino}&limite=5`),
    expectStatus: 200, check: (r) => r.body.total > 0,
  });

  await expect({
    id: "TC-004", module: "Disponibilidad", scenario: "Mapa de asientos con estado por tramo",
    input: `corrida ${corrida.corrida_id}`, expected: "200 con asientos",
    fn: () => api("GET", `/api/corridas/${corrida.corrida_id}/asientos?origen=${origen}&destino=${destino}`),
    expectStatus: 200, check: (r) => r.body.asientos.length > 0,
  });

  await expect({
    id: "TC-005", module: "Tarifas", scenario: "Tarifa vigente devuelve precio base positivo",
    input: `${origen}→${destino}`, expected: "200 precio_base > 0",
    fn: () => api("GET", `/api/tarifas?origen=${origen}&destino=${destino}`),
    expectStatus: 200, check: (r) => r.body.data.length > 0 && Number(r.body.data[0].precio_base) > 0,
  });

  const asiento = await freeSeat(corrida.corrida_id, origen, destino);
  const clienteId = await crearCliente();

  const reserva = await expect({
    id: "TC-006", module: "Venta", scenario: "Reservación válida bloquea el asiento y congela precio",
    input: { cliente_id: clienteId, corrida: corrida.corrida_id, asiento }, expected: "201 pendiente con total > 0",
    fn: () => api("POST", "/api/reservaciones", {
      cliente_id: clienteId, corrida_id: corrida.corrida_id, origen_id: origen, destino_id: destino,
      canal_venta: "web",
      pasajeros: [{ nombre: "Ana", apellidos: "Prueba E2E", tipo_tarifa_id: 1, categoria_id: 1, asiento_id: asiento }],
    }),
    expectStatus: 201,
    check: (r) => r.body.estado === "pendiente" && money(r.body.total) > 0,
  });

  if (reserva?.body?.reservacion_id) {
    const rid = reserva.body.reservacion_id;
    await expect({
      id: "TC-007", module: "Venta", scenario: "Consulta de reservación con detalle y asiento",
      input: rid, expected: "200 con detalles",
      fn: () => api("GET", `/api/reservaciones/${rid}`), expectStatus: 200,
      check: (r) => r.body.detalles.length === 1,
    });

    await expect({
      id: "TC-008", module: "Pagos", scenario: "Pago con monto distinto al total es rechazado",
      input: { rid, monto: 1 }, expected: "422 MONTO_NO_COINCIDE",
      fn: () => api("POST", "/api/pagos", { reservacion_id: rid, metodo_pago: "efectivo", referencia: `BAD-${rid}`, monto: 1 }),
      expectStatus: 422,
      check: (r) => r.status === 422 && r.body?.error?.code === "MONTO_NO_COINCIDE",
    });

    const pago = await expect({
      id: "TC-009", module: "Pagos", scenario: "Pago aprobado emite boleto y ocupa el asiento",
      input: { rid }, expected: "200 con boleto y asiento vendido",
      fn: () => api("POST", "/api/pagos", { reservacion_id: rid, metodo_pago: "efectivo", referencia: `E2E-${rid}` }),
      expectStatus: 200, check: (r) => r.body.boletos.length === 1,
    });

    const boletoId = pago?.body?.boletos?.[0];
    if (boletoId) {
      await expect({
        id: "TC-010", module: "Boletos", scenario: "Consulta de boleto con corrida, ruta y asientos",
        input: boletoId, expected: "200 con datos completos",
        fn: () => api("GET", `/api/boletos/${boletoId}`), expectStatus: 200,
        check: (r) => r.body.estado === "vigente" && r.body.asientos,
      });

      await expect({
        id: "TC-011", module: "Pagos", scenario: "Reintento del mismo pago es idempotente (no duplica boletos)",
        input: `referencia E2E-${rid}`, expected: "200 idempotente=true",
        fn: () => api("POST", "/api/pagos", { reservacion_id: rid, metodo_pago: "efectivo", referencia: `E2E-${rid}` }),
        check: (r) => r.body.idempotente === true,
      });

      await expect({
        id: "TC-012", module: "Cancelaciones", scenario: "Cancelación reembolsa al monedero y libera el asiento",
        input: boletoId, expected: "201 abonado",
        fn: () => api("POST", "/api/cancelaciones", { boleto_id: boletoId, motivo: "prueba", abonar_monedero: true }),
        expectStatus: 201, check: (r) => r.body.estado_reembolso === "abonado",
      });

      await expect({
        id: "TC-013", module: "Cancelaciones", scenario: "Doble cancelación es bloqueada (idempotencia del reembolso)",
        input: boletoId, expected: "409 BOLETO_NO_CANCELABLE",
        fn: () => api("POST", "/api/cancelaciones", { boleto_id: boletoId, abonar_monedero: true }),
        expectStatus: 409,
        check: (r) => r.status === 409,
      });
    }
  }

  /* ---------------------- Pruebas negativas ---------------------- */
  const asiento2 = await freeSeat(corrida.corrida_id, origen, destino);
  const r1 = await api("POST", "/api/reservaciones", {
    cliente_id: clienteId, corrida_id: corrida.corrida_id, origen_id: origen, destino_id: destino,
    pasajeros: [{ nombre: "Luis", apellidos: "Ocupa", tipo_tarifa_id: 1, categoria_id: 1, asiento_id: asiento2 }],
  });
  await expect({
    id: "TC-014", module: "Disponibilidad", scenario: "Asiento ya bloqueado no se puede reservar",
    input: asiento2, expected: "409 ASIENTO_OCUPADO",
    fn: () => api("POST", "/api/reservaciones", {
      cliente_id: clienteId, corrida_id: corrida.corrida_id, origen_id: origen, destino_id: destino,
      pasajeros: [{ nombre: "Eva", apellidos: "Reintento", tipo_tarifa_id: 1, categoria_id: 1, asiento_id: asiento2 }],
    }),
    expectStatus: 409,
    check: (r) => r.body?.error?.code === "ASIENTO_OCUPADO",
  });
  if (r1.body?.reservacion_id) {
    await api("POST", "/api/pagos", { reservacion_id: r1.body.reservacion_id, metodo_pago: "efectivo", referencia: `E2E2-${r1.body.reservacion_id}` });
  }

  await expect({
    id: "TC-015", module: "Catálogo", scenario: "Corrida inexistente devuelve 404",
    input: "corrida 99999999", expected: "404",
    fn: () => api("GET", "/api/corridas/99999999"), expectStatus: 404,
  });

  await expect({
    id: "TC-016", module: "Catálogo", scenario: "Trayecto inválido en la ruta es rechazado",
    input: "origen=1 destino=394", expected: "422 RUTA_INVALIDA",
    fn: () => api("POST", "/api/reservaciones", {
      cliente_id: clienteId, corrida_id: corrida.corrida_id, origen_id: 1, destino_id: 394,
      pasajeros: [{ nombre: "X", apellidos: "Y", tipo_tarifa_id: 1, categoria_id: 1, asiento_id: asiento2 }],
    }),
    expectStatus: 422,
    check: (r) => r.body?.error?.code === "RUTA_INVALIDA",
  });

  await expect({
    id: "TC-017", module: "Clientes", scenario: "Cliente inexistente devuelve 404",
    input: "cliente 99999999", expected: "404",
    fn: () => api("GET", "/api/clientes/99999999/historial"), expectStatus: 404,
  });

  await expect({
    id: "TC-018", module: "Seguridad", scenario: "Inyección SQL en parámetro no altera el esquema",
    input: "origen=1;DROP TABLE boleto", expected: "400/422 y tabla intacta",
    fn: async () => {
      const r = await api("GET", "/api/corridas?origen=1%3BDROP%20TABLE%20boleto&destino=84");
      const check = await api("GET", "/api/meta");
      return { ...r, body: { respuesta: r.body, tablas: check.body.tablas } };
    },
    expectStatus: 400,
    check: (r) => r.body.tablas === 30,
  });

  await expect({
    id: "TC-019", module: "Seguridad", scenario: "Consola SQL rechaza sentencias de escritura",
    input: "DELETE FROM boleto", expected: "422 SOLO_LECTURA",
    fn: () => api("POST", "/api/sql", { sql: "DELETE FROM boleto" }),
    expectStatus: 422,
    check: (r) => r.body?.error?.code === "SOLO_LECTURA",
  });

  await expect({
    id: "TC-020", module: "Seguridad", scenario: "Consola SQL rechaza múltiples sentencias",
    input: "SELECT 1; DROP TABLE boleto", expected: "422",
    fn: () => api("POST", "/api/sql", { sql: "SELECT 1; DROP TABLE boleto" }),
    expectStatus: 422,
    check: (r) => r.body?.error?.code === "UNA_SENTENCIA",
  });

  await expect({
    id: "TC-021", module: "Seguridad", scenario: "Consola SQL permite SELECT y limita filas",
    input: "SELECT * FROM terminal LIMIT 5", expected: "200 filas<=500",
    fn: () => api("POST", "/api/sql", { sql: "SELECT * FROM terminal LIMIT 5" }),
    expectStatus: 200, check: (r) => r.body.filas <= 500,
  });

  await expect({
    id: "TC-022", module: "Reportes", scenario: "Reporte administrativo agrega ingresos y ocupación",
    input: "GET /api/admin/reportes", expected: "200 con resumen",
    fn: () => api("GET", "/api/admin/reportes"), expectStatus: 200,
    check: (r) => r.body.resumen && Array.isArray(r.body.ventas_por_dia),
  });

  /* --------------------- Concurrencia real --------------------- */
  const asiento3 = await freeSeat(corrida.corrida_id, origen, destino);
  const dos = await Promise.all([
    api("POST", "/api/reservaciones", {
      cliente_id: clienteId, corrida_id: corrida.corrida_id, origen_id: origen, destino_id: destino,
      pasajeros: [{ nombre: "Conc", apellidos: "Uno", tipo_tarifa_id: 1, categoria_id: 1, asiento_id: asiento3 }],
    }),
    api("POST", "/api/reservaciones", {
      cliente_id: clienteId, corrida_id: corrida.corrida_id, origen_id: origen, destino_id: destino,
      pasajeros: [{ nombre: "Conc", apellidos: "Dos", tipo_tarifa_id: 1, categoria_id: 1, asiento_id: asiento3 }],
    }),
  ]);
  const exitos = dos.filter((r) => r.status === 201).length;
  const conflictos = dos.filter((r) => r.status === 409).length;
  record({
    id: "TC-023", module: "Concurrencia", scenario: "Dos compradores simultáneos por el mismo asiento: sin sobreventa",
    input: { asiento: asiento3 }, expected: "1 creada + 1 conflicto 409",
    obtained: { exitos, conflictos, estados: dos.map((d) => d.status) },
    ms: Math.max(...dos.map((d) => d.ms)),
    status: exitos === 1 && conflictos === 1 ? "PASS" : "FAIL",
  });
  for (const r of dos) {
    if (r.status === 201) {
      await api("POST", "/api/pagos", { reservacion_id: r.body.reservacion_id, metodo_pago: "efectivo", referencia: `CONC-${r.body.reservacion_id}` });
    }
  }

  /* ------------------------- Resumen ------------------------- */
  const total = results.length;
  const pass = results.filter((r) => r.status === "PASS").length;
  const fail = results.filter((r) => r.status === "FAIL").length;
  const bloqueadas = results.filter((r) => r.status === "BLOCKED").length;
  const report = {
    generated_at: new Date().toISOString(),
    base_url: BASE,
    resumen: { total, pass, fail, blocked: bloqueadas, tasa: `${Math.round((pass / total) * 100)}%` },
    resultados: results,
  };
  writeFileSync(join(OUT, "test_report.json"), JSON.stringify(report, null, 2));
  console.log(`\n${"─".repeat(60)}\nTotal ${total} · PASS ${pass} · FAIL ${fail} · ${report.resumen.tasa}`);
  console.log(`Evidencia: evidencia/local/test_report.json`);
  process.exit(fail === 0 ? 0 : 1);
};

main().catch((e) => {
  console.error("Error fatal en el runner:", e);
  process.exit(2);
});
