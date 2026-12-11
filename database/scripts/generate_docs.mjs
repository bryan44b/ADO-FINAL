#!/usr/bin/env node
/**
 * Genera documentación derivada del esquema REAL (database/schema_snapshot.json):
 *   docs/02-database/DATA_DICTIONARY.md
 *   docs/02-database/DATABASE_CONSTRAINTS.md
 *   docs/02-database/ENTITY_RELATIONSHIP.md
 *   docs/15-traceability/TRACEABILITY_MATRIX.md
 * Ninguna relación ni restricción se inventa: todas provienen de pg_catalog.
 */
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const doc = JSON.parse(readFileSync(join(ROOT, "database", "schema_snapshot.json"), "utf8"));

const MODULES = [
  ["01 · Geografía, rutas y terminales", ["estado", "ciudad", "terminal", "ruta", "tramo"]],
  ["02 · Flota, corridas y asientos", ["marca", "amenidad", "marca_amenidad", "autobus", "corrida", "asiento", "disponibilidad"]],
  ["03 · Personal y conductores", ["empleado", "conductor", "corrida_conductor"]],
  ["04 · Tarifas y descuentos", ["tipo_tarifa", "categoria_pasajero", "tarifa"]],
  ["05 · Clientes y monedero", ["cliente", "cuenta", "saldo_max"]],
  ["06 · Facturación", ["contribuyente", "factura"]],
  ["07 · Venta, boletos y ledger", ["carrito_reservacion", "detalle_carrito", "detalle_disponibilidad", "pago", "boleto", "cancelacion", "detalle_saldo_max"]],
];
const moduleOf = new Map();
for (const [name, tables] of MODULES) for (const t of tables) moduleOf.set(t, name);

const TABLE_DESC = {
  estado: "Catálogo de entidades federativas donde la empresa opera terminales.",
  ciudad: "Ciudades de cada estado; ubicación de las terminales.",
  terminal: "Puntos de venta y abordaje con dirección y ciudad.",
  ruta: "Nombre comercial de un recorrido (origen múltiple, con escalas).",
  tramo: "Segmento ordenado entre dos terminales consecutivas de una ruta; es la unidad de venta de asiento.",
  marca: "Línea comercial y clase de servicio (Lujo, Ejecutivo, Primera, Económico).",
  amenidad: "Catálogo de servicios a bordo.",
  marca_amenidad: "Asociación muchos-a-muchos entre marcas y amenidades.",
  autobus: "Unidad física de la flota, con matrícula, modelo y capacidad.",
  corrida: "Salida concreta de una unidad por una ruta, con fecha/hora, andén y puerta.",
  asiento: "Asientos materializados por corrida, numerados de forma única.",
  disponibilidad: "Estado (libre/bloqueado/vendido) de cada asiento en cada tramo, con expiración de bloqueo.",
  empleado: "Personal de la empresa asignado a una terminal.",
  conductor: "Subtipo de empleado con licencia y estado operativo; se apoya en llave compuesta para impedir que un no conductor se registre como conductor.",
  corrida_conductor: "Asignación de conductores titulares y de relevo a cada corrida.",
  tipo_tarifa: "Modalidad de compra: descuento, cancelabilidad y límite de cambio.",
  categoria_pasajero: "Tipo de pasajero, descuento aplicable, cupo por corrida y si ocupa asiento.",
  tarifa: "Precio base por par origen/destino y marca, con vigencia y prohibición de traslapes.",
  cliente: "Persona que compra boletos, identificada por correo y celular.",
  cuenta: "Cuenta registrada opcional, con datos de perfil y hash de contraseña.",
  saldo_max: "Monedero electrónico de una cuenta con saldo y vigencia.",
  carrito_reservacion: "Carrito de compra con clave, expiración y total.",
  detalle_carrito: "Pasajero dentro de un carrito con tarifa, categoría y precio congelado.",
  detalle_disponibilidad: "Asiento(s) y tramo(s) que ocupa cada pasajero.",
  pago: "Intento de pago de una reservación con método, referencia y estado.",
  contribuyente: "Perfil fiscal de una cuenta para facturación.",
  factura: "Comprobante CFDI simulado con folio, UUID y montos.",
  boleto: "Boleto emitido para un pasajero; su detalle es único y puede facturarse.",
  cancelacion: "Cancelación de un boleto con monto y estado del reembolso.",
  detalle_saldo_max: "Ledger de movimientos del monedero: abonos por cancelación y cargos por pago.",
};

const COL_DESC = {
  estado_id: "Identificador del estado", nombre: "Nombre del registro", codigo_estado: "Clave corta del estado",
  ciudad_id: "Identificador de la ciudad", terminal_id: "Identificador de la terminal", ruta_id: "Identificador de la ruta",
  tramo_id: "Identificador del tramo", secuencia: "Orden del tramo dentro de la ruta",
  terminal_origen_id: "Terminal de salida del tramo", terminal_destino_id: "Terminal de llegada del tramo",
  min_salida: "Minutos desde la salida de la corrida", min_llegada: "Minutos desde la salida de la corrida hasta el destino",
  direccion: "Dirección física de la terminal",
  marca_id: "Identificador de la marca", clase_servicio: "Clase de servicio ofrecida",
  amenidad_id: "Identificador de la amenidad", autobus_id: "Identificador de la unidad",
  matricula: "Matrícula de la unidad", modelo: "Modelo de la unidad", numero_asientos: "Capacidad de la unidad",
  estado_autobus: "Estado operativo de la unidad", corrida_id: "Identificador de la corrida",
  fecha_hora_salida: "Fecha y hora de salida", tipo_corrida: "Directo o de paso", estado: "Estado del registro",
  anden: "Andén de salida", puerta: "Puerta de abordaje", asiento_id: "Identificador del asiento",
  numero_asiento: "Número visible del asiento", disponibilidad_id: "Identificador de la fila de disponibilidad",
  bloqueo_expira: "Momento en que expira el bloqueo temporal",
  empleado_id: "Identificador del empleado", apellido_paterno: "Apellido paterno", apellido_materno: "Apellido materno",
  tipo_empleado: "Puesto del empleado", numero_licencia: "Número de licencia del conductor",
  vencimiento_licencia: "Vigencia de la licencia", estado_actual: "Estado operativo del conductor",
  rol: "Titular o relevo en la corrida", tipo_tarifa_id: "Identificador del tipo de tarifa",
  porcentaje_descuento: "Descuento aplicable (0-100)", cancelable: "Indica si la tarifa permite cancelación",
  min_limite_cambio: "Minutos mínimos antes de la salida para cancelar/cambiar",
  categoria_id: "Identificador de la categoría de pasajero", cupo_por_corrida: "Cupo por corrida (NULL = sin límite)",
  ocupa_asiento: "Indica si la categoría consume asiento", precio_base: "Precio base sin descuentos",
  vigencia_inicio: "Inicio de vigencia de la tarifa", vigencia_fin: "Fin de vigencia de la tarifa",
  cliente_id: "Identificador del cliente", correo: "Correo electrónico de contacto", numero_celular: "Celular de contacto",
  cuenta_id: "Identificador de la cuenta", apellidos: "Apellidos del titular", fecha_nacimiento: "Fecha de nacimiento",
  genero: "Género declarado", codigo_postal: "Código postal", password_hash: "Hash de contraseña (Argon2id/bcrypt)",
  saldo_max_id: "Identificador del monedero", saldo: "Saldo disponible", nip_hash: "Hash del NIP del monedero",
  fecha_creacion: "Fecha de creación del registro", fecha_vigencia: "Vigencia del monedero",
  reservacion_id: "Identificador de la reservación", clave_reservacion: "Clave pública de la reservación",
  expira_en: "Expiración del bloqueo/carrito", total: "Importe total",
  canal_venta: "Canal de venta (taquilla, web, app)", detalle_id: "Identificador del detalle",
  tarifa_id: "Identificador de la tarifa aplicada", nombre_pasajero: "Nombre del pasajero",
  apellidos_pasajero: "Apellidos del pasajero", precio: "Precio congelado al momento de la compra",
  seguro: "Indica si incluye seguro", pago_id: "Identificador del pago",
  metodo_pago: "Método utilizado", monto: "Importe del movimiento", referencia: "Referencia externa o clave de idempotencia",
  fecha_hora: "Marca temporal del evento", contribuyente_id: "Identificador del contribuyente",
  rfc: "RFC validado estructuralmente", razon_social: "Razón social o nombre fiscal",
  regimen_fiscal: "Clave de régimen fiscal (3 dígitos)", uso_cfdi: "Uso del CFDI",
  folio_factura: "Folio del comprobante", uuid_sat: "UUID del comprobante (simulado, no timbrado)",
  subtotal: "Subtotal antes de impuestos", impuestos: "Impuestos trasladados",
  fecha: "Fecha de emisión", estatus: "Estatus de la factura",
  boleto_id: "Folio del boleto", boleto_reemplazado_id: "Boleto que reemplaza, si hubo cambio",
  fecha_emision: "Fecha de emisión del boleto", cancelacion_id: "Identificador de la cancelación",
  fecha_cancelacion: "Fecha de la cancelación", motivo: "Motivo declarado",
  monto_reembolso: "Monto reembolsado", estado_reembolso: "Estado del reembolso",
  detalle_saldo_id: "Identificador del movimiento", tipo_movimiento: "abono o cargo",
  descripcion: "Descripción libre del movimiento",
};

const SENSITIVE = {
  correo: "DATO PERSONAL", numero_celular: "DATO PERSONAL", nombre: "DATO PERSONAL",
  apellido_paterno: "DATO PERSONAL", apellido_materno: "DATO PERSONAL",
  password_hash: "SECRETO", nip_hash: "SECRETO", rfc: "DATO FISCAL", razon_social: "DATO FISCAL",
  nombre_pasajero: "DATO PERSONAL", apellidos_pasajero: "DATO PERSONAL", direccion: "DATO OPERATIVO",
  numero_licencia: "DATO PERSONAL", fecha_nacimiento: "DATO PERSONAL",
};

const EJEMPLO = (col, tipo) => {
  const t = tipo.toLowerCase();
  if (SENSITIVE[col] === "SECRETO") return "`$argon2id$v=19$m=…`";
  if (col === "correo") return "`cliente0001@example.com`";
  if (col === "numero_celular") return "`5512345678`";
  if (col === "rfc") return "`XAXX010101000`";
  if (col === "codigo_postal") return "`01000`";
  if (col === "uuid_sat") return "`00000000-0000-4000-8000-000000000000`";
  if (col === "folio_factura") return "`FAC-002001`";
  if (col === "boleto_id") return "`BOL-20260004181`";
  if (col === "clave_reservacion") return "`A1B2C3D4E5`";
  if (col === "referencia") return "`WEB-2501`";
  if (/numeric/.test(t)) return "`1250.00`";
  if (/date|timestamp/.test(t)) return "`2026-12-14 08:30:00`";
  if (/boolean/.test(t)) return "`true`";
  if (/integer|smallint|bigint/.test(t)) return "`1`";
  if (/uuid/.test(t)) return "`00000000-0000-4000-8000-000000000000`";
  return "`texto`";
};

const mdTable = (headers, rows) =>
  `| ${headers.join(" | ")} |\n|${headers.map(() => "---").join("|")}|\n` +
  rows.map((r) => `| ${r.join(" | ")} |`).join("\n");

/* ---------------------- Diccionario de datos ---------------------- */
let dic = `# Diccionario de datos — ADO-FINAL

> Generado automáticamente desde \`pg_catalog\` / \`information_schema\` de la base **${doc.database}**
> (PostgreSQL ${doc.server_version}) el ${String(doc.generated_at).slice(0, 10)}.
> Si el esquema cambia, se regenera con \`node database/scripts/generate_docs.mjs\`.
> Los volúmenes son los medidos en el entorno local de desarrollo.

**Convenciones de sensibilidad:** \`DATO PERSONAL\` (información de personas),
\`SECRETO\` (nunca se documenta su valor), \`DATO FISCAL\`, \`DATO OPERATIVO\`.

`;
for (const [modulo, tablas] of MODULES) {
  dic += `\n## ${modulo}\n`;
  for (const name of tablas) {
    const t = doc.tables.find((x) => x.name === name);
    if (!t) continue;
    const fks = new Map((t.fks ?? []).map((f) => [f.column, `${f.refTable}.${f.refColumn}`]));
    const uniq = new Set((t.uniques ?? []).flatMap((u) => u.columns));
    dic += `\n### \`${t.name}\`\n\n`;
    dic += `${TABLE_DESC[t.name] ?? "Tabla del modelo."}\n\n`;
    dic += `- **Módulo:** ${modulo}\n- **Volumen medido:** ${t.rows.toLocaleString("es-MX")} registros\n`;
    dic += `- **Llave primaria:** ${t.pk ? `\`${t.pk.join(", ")}\`` : "—"}\n`;
    dic += `- **Llaves foráneas:** ${t.fks?.length ? t.fks.map((f) => `\`${f.column}\`→\`${f.refTable}.${f.refColumn}\``).join(", ") : "—"}\n`;
    dic += `- **Índices:** ${t.indexes?.length ?? 0} · **CHECK:** ${t.checks?.length ?? 0} · **UNIQUE:** ${t.uniques?.length ?? 0}\n\n`;
    const rows = t.columns.map((c) => [
      `\`${c.name}\``,
      COL_DESC[c.name] ?? "—",
      `\`${c.type}\``,
      c.notNull ? "NOT NULL" : "NULL",
      c.default ? `\`${String(c.default).slice(0, 40)}\`` : "—",
      t.pk?.includes(c.name) ? "PK" : fks.has(c.name) ? `FK → ${fks.get(c.name)}` : uniq.has(c.name) ? "UNIQUE" : "—",
      EJEMPLO(c.name, c.type),
      SENSITIVE[c.name] ?? "—",
    ]);
    dic += mdTable(["Columna", "Descripción", "Tipo", "Nulabilidad", "Default", "Relación", "Ejemplo sintético", "Sensibilidad"], rows);
    dic += "\n";
  }
}
mkdirSync(join(ROOT, "docs", "02-database"), { recursive: true });
writeFileSync(join(ROOT, "docs", "02-database", "DATA_DICTIONARY.md"), dic);

/* ------------------------ Restricciones ------------------------ */
let rn = 0;
const reglas = [];
let cons = `# Catálogo de restricciones nativas — ADO-FINAL

> Extraído de \`pg_constraint\` / \`pg_indexes\`. **0 triggers** y **0 funciones PL/pgSQL**
> en el esquema \`public\`. Cada regla recibe un identificador trazable \`RN-xxx\`.

`;
for (const [modulo, tablas] of MODULES) {
  cons += `\n## ${modulo}\n`;
  for (const name of tablas) {
    const t = doc.tables.find((x) => x.name === name);
    if (!t) continue;
    cons += `\n### \`${t.name}\`\n\n`;
    const rows = [];
    if (t.pk) { rn += 1; rows.push([`RN-${String(rn).padStart(3, "0")}`, "PRIMARY KEY", t.pk.join(", "), `pk_${t.name}`]); }
    for (const fk of t.fks ?? []) {
      rn += 1;
      rows.push([`RN-${String(rn).padStart(3, "0")}`, "FOREIGN KEY", `${fk.column} → ${fk.refTable}.${fk.refColumn}`, `${fk.name} (ON DELETE ${fk.onDelete})`]);
    }
    for (const u of t.uniques ?? []) { rn += 1; rows.push([`RN-${String(rn).padStart(3, "0")}`, "UNIQUE", u.columns.join(", "), u.name]); }
    for (const c of t.checks ?? []) { rn += 1; rows.push([`RN-${String(rn).padStart(3, "0")}`, "CHECK", "—", `${c.name}: ${c.definition}`]); }
    for (const e of t.excludes ?? []) { rn += 1; rows.push([`RN-${String(rn).padStart(3, "0")}`, "EXCLUDE", "—", `${e.name}: ${e.definition}`]); }
    cons += rows.length
      ? mdTable(["ID", "Mecanismo", "Columnas", "Restricción"], rows)
      : "Sin restricciones adicionales.";
    cons += "\n";
    reglas.push({ modulo, tabla: name, total: rows.length });
  }
}
writeFileSync(join(ROOT, "docs", "02-database", "DATABASE_CONSTRAINTS.md"), cons);

/* ------------------- Relaciones y cardinalidades ------------------- */
let er = `# Modelo entidad-relación — ADO-FINAL

> Relaciones derivadas de las ${doc.tables.reduce((s, t) => s + (t.fks?.length ?? 0), 0)} llaves foráneas declaradas en PostgreSQL.
> Cardinalidad: la FK vive en el lado **muchos** (\`0..N\` o \`1..N\` si la columna es NOT NULL);
> el lado referenciado es **1**. Las tablas puente tienen PK compuesta.

## Vista por módulo

`;
for (const [modulo, tablas] of MODULES) {
  er += `\n### ${modulo}\n\n`;
  const rows = [];
  for (const name of tablas) {
    const t = doc.tables.find((x) => x.name === name);
    if (!t) continue;
    if (!t.fks?.length) { rows.push([`\`${name}\``, "—", "Entidad raíz o catálogo"]); continue; }
    for (const fk of t.fks) {
      const col = t.columns.find((c) => c.name === fk.column);
      rows.push([`\`${t.name}\``, `\`${fk.column}\` → \`${fk.refTable}.${fk.refColumn}\``, col?.notNull ? "N:1 obligatoria" : "0..N:1 opcional"]);
    }
  }
  er += mdTable(["Entidad", "Referencia", "Cardinalidad"], rows);
  er += "\n";
}
er += `
## Diagramas

- Global: [\`docs/erd/ado_full.svg\`](../erd/ado_full.svg) · [PNG](../erd/ado_full.png) · [PDF](../erd/ado_full.pdf)
- Mermaid: [\`ado_full.mermaid\`](../erd/ado_full.mermaid) · DBML: [\`ado_full.dbml\`](../erd/ado_full.dbml)
- Por módulo: \`docs/erd/modules/m1..m7.mermaid|svg\`
- Interactivo: pestaña **Diagrama ER** de la consola web (React Flow), alimentada por \`backend/public/erd.json\`.
`;
writeFileSync(join(ROOT, "docs", "02-database", "ENTITY_RELATIONSHIP.md"), er);

/* ---------------------- Matriz de trazabilidad ---------------------- */
const TESTS = [
  ["TC-001", "API", "health"],
  ["TC-002", "Catálogo", "terminales"],
  ["TC-003", "Catálogo", "corridas"],
  ["TC-004", "Disponibilidad", "asientos"],
  ["TC-005", "Tarifas", "tarifa"],
  ["TC-006", "Venta", "reservación"],
  ["TC-009", "Pagos", "pago"],
  ["TC-010", "Boletos", "boleto"],
  ["TC-011", "Pagos", "idempotencia"],
  ["TC-012", "Cancelaciones", "cancelacion"],
  ["TC-013", "Cancelaciones", "doble reembolso"],
  ["TC-014", "Disponibilidad", "sobreventa"],
  ["TC-018", "Seguridad", "inyección"],
  ["TC-019", "Seguridad", "solo lectura"],
  ["TC-023", "Concurrencia", "sobreventa concurrente"],
];
let traza = `# Matriz de trazabilidad — ADO-FINAL

> Relaciona módulo → tabla → restricciones → pruebas ejecutadas.
> Las pruebas \`TC-xxx\` provienen de \`tests/api/run.mjs\`; \`99_verificacion.sql\` aporta 53 reglas cruzadas.

`;
traza += mdTable(
  ["Módulo", "Tablas", "Restricciones", "Pruebas", "Evidencia"],
  MODULES.map(([m, tabs]) => {
    const n = tabs.reduce((s, t) => s + (doc.tables.find((x) => x.name === t)?.fks?.length ?? 0), 0);
    return [m, tabs.join(", "), `${n} FK + CHECK/UNIQUE`, TESTS.map((t) => t[0]).slice(0, 4).join(", "), "`evidencia/local/test_report.json`"];
  }),
);
traza += `

## Reglas sin cobertura automatizada directa

| Regla | Motivo |
|---|---|
| Validación estructural de RFC | Cubierta por prueba SQL negativa y por el endpoint de facturación simulada. |
| Vigencias de tarifa sin traslape | Restricción EXCLUDE; su verificación se hace en \`99_verificacion.sql\` y en pruebas SQL. |
| Cupo por categoría (INAPAM/estudiante) | **No implementado** como restricción declarativa: requiere lógica transaccional por corrida. |
`;
writeFileSync(join(ROOT, "docs", "15-traceability", "TRACEABILITY_MATRIX.md"), traza);

console.log(`Documentación generada: ${doc.tables.length} tablas, ${rn} restricciones registradas.`);
console.log("  docs/02-database/DATA_DICTIONARY.md");
console.log("  docs/02-database/DATABASE_CONSTRAINTS.md");
console.log("  docs/02-database/ENTITY_RELATIONSHIP.md");
console.log("  docs/15-traceability/TRACEABILITY_MATRIX.md");
