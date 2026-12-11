#!/usr/bin/env node
/**
 * Genera la representación gráfica de ADO-FINAL a partir del esquema REAL de PostgreSQL.
 * Entrada: JSON de database/scripts/introspect.sql
 * Salidas: docs/erd/*.mermaid|.dbml, docs/erd/svg|png|pdf, backend/public/erd.json
 *
 * No inventa relaciones: todo sale de pg_catalog.
 */
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { execFileSync } from "node:child_process";

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = join(HERE, "..", "..");
const OUT = join(ROOT, "docs", "erd");

const MODULES = [
  { id: "m1", name: "01 · Geografía, rutas y terminales", color: "#2dd4bf", tables: ["estado", "ciudad", "terminal", "ruta", "tramo"] },
  { id: "m2", name: "02 · Flota, corridas y asientos", color: "#60a5fa", tables: ["marca", "amenidad", "marca_amenidad", "autobus", "corrida", "asiento", "disponibilidad"] },
  { id: "m3", name: "03 · Personal y conductores", color: "#a78bfa", tables: ["empleado", "conductor", "corrida_conductor"] },
  { id: "m4", name: "04 · Tarifas y descuentos", color: "#fbbf24", tables: ["tipo_tarifa", "categoria_pasajero", "tarifa"] },
  { id: "m5", name: "05 · Clientes y monedero", color: "#34d399", tables: ["cliente", "cuenta", "saldo_max"] },
  { id: "m6", name: "06 · Facturación", color: "#f472b6", tables: ["contribuyente", "factura"] },
  { id: "m7", name: "07 · Venta, boletos y ledger", color: "#fb923c", tables: ["carrito_reservacion", "detalle_carrito", "detalle_disponibilidad", "pago", "boleto", "cancelacion", "detalle_saldo_max"] },
];

const srcFile = process.argv[2] || join(ROOT, "database", "schema_snapshot.json");
const doc = JSON.parse(readFileSync(srcFile, "utf8"));
const byName = new Map(doc.tables.map((t) => [t.name, t]));
const moduleOf = new Map();
for (const m of MODULES) for (const t of m.tables) moduleOf.set(t, m);

const known = new Set(MODULES.flatMap((m) => m.tables));
const extra = doc.tables.map((t) => t.name).filter((n) => !known.has(n));
if (extra.length) {
  MODULES.push({ id: "m8", name: "08 · Módulos adicionales", color: "#94a3b8", tables: extra });
  for (const t of extra) moduleOf.set(t, MODULES.at(-1));
}

mkdirSync(OUT, { recursive: true });
mkdirSync(join(OUT, "modules"), { recursive: true });
mkdirSync(join(ROOT, "backend", "public"), { recursive: true });
mkdirSync(join(ROOT, "docs"), { recursive: true });

const esc = (s) => String(s ?? "").replace(/\|/g, "\\|").replace(/"/g, "'");

/* ---------------------------- Mermaid ---------------------------- */
function mermaid(tables, title) {
  const lines = [
    "---",
    `title: ${title}`,
    "---",
    "erDiagram",
    "  direction LR",
  ];
  for (const t of tables) {
    lines.push(`  %% ${t.name} — ${t.rows} filas`);
    lines.push(`  ${t.name} {`);
    for (const c of t.columns) {
      const flags = [];
      if (t.pk?.includes(c.name)) flags.push("PK");
      for (const fk of t.fks ?? []) if (fk.column === c.name) flags.push("FK");
      const type = c.type.replace(/\s+/g, "_").replace(/[()]/g, "");
      lines.push(`    ${type} ${c.name}${flags.length ? " " + flags.join(",") : ""}`);
    }
    lines.push("  }");
  }
  const seen = new Set();
  for (const t of tables) {
    for (const fk of t.fks ?? []) {
      if (!byName.has(fk.refTable)) continue;
      if (!tables.some((x) => x.name === fk.refTable)) continue;
      const key = `${t.name}.${fk.column}->${fk.refTable}`;
      if (seen.has(key)) continue;
      seen.add(key);
      lines.push(`  ${fk.refTable} ||--o{ ${t.name} : "${esc(fk.column)}"`);
    }
  }
  return lines.join("\n") + "\n";
}

/* ------------------------------ DBML ------------------------------ */
function dbml(tables) {
  const out = [
    "// ADO-FINAL — DBML generado desde pg_catalog",
    `// Base: ${doc.database} · PostgreSQL ${doc.server_version}`,
    "",
  ];
  for (const t of tables) {
    out.push(`Table ${t.name} {`);
    for (const c of t.columns) {
      const parts = [`  ${c.name} ${c.type.replace(/\s+/g, "_")}`];
      const settings = [];
      if (t.pk?.includes(c.name)) settings.push("pk");
      if (c.notNull && !t.pk?.includes(c.name)) settings.push("not null");
      if (c.identity) settings.push("increment");
      out.push(parts[0] + (settings.length ? ` [${settings.join(", ")}]` : ""));
    }
    out.push("");
    for (const fk of t.fks ?? []) {
      if (!byName.has(fk.refTable)) continue;
      out.push(`  Ref: ${t.name}.${fk.column} > ${fk.refTable}.${fk.refColumn}`);
    }
    out.push("}", "");
  }
  return out.join("\n");
}

/* ------------------------------- SVG ------------------------------- */
const W = 300, HDR = 34, LIN = 17, PAD = 12;

function svg(tables, title, subtitle) {
  const moduleTables = new Map(MODULES.map((m) => [m.id, []]));
  for (const t of tables) {
    const m = moduleOf.get(t.name);
    if (m && moduleTables.has(m.id)) moduleTables.get(m.id).push(t);
  }
  const colGap = 56, rowGap = 46, marginX = 60, marginY = 92;
  const pos = new Map();
  const headers = [];
  let x = marginX, maxH = 0;
  for (const m of MODULES) {
    const list = moduleTables.get(m.id) ?? [];
    if (!list.length) continue;
    let y = marginY + 56;
    const startY = y;
    for (const t of list) {
      const h = HDR + t.columns.length * LIN + PAD;
      pos.set(t.name, { x, y, w: W, h, color: m.color });
      y += h + rowGap;
    }
    maxH = Math.max(maxH, y);
    headers.push({ x, y: startY - 34, text: m.name, color: m.color });
    x += W + colGap;
  }
  const width = x - colGap + marginX;
  const height = maxH + marginY;

  const parts = [];
  parts.push(`<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" font-family="Inter, 'Segoe UI', system-ui, sans-serif">`);
  parts.push(`<defs><filter id="sh" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="2" stdDeviation="4" flood-opacity="0.28"/></filter></defs>`);
  parts.push(`<rect width="100%" height="100%" fill="#0b1220"/>`);
  parts.push(`<text x="${marginX}" y="44" fill="#e2e8f0" font-size="26" font-weight="700">${escapeXml(title)}</text>`);
  parts.push(`<text x="${marginX}" y="68" fill="#7c8aa5" font-size="13">${escapeXml(subtitle)}</text>`);

  // aristas primero
  for (const t of tables) {
    const a = pos.get(t.name);
    if (!a) continue;
    for (const fk of t.fks ?? []) {
      const b = pos.get(fk.refTable);
      if (!b) continue;
      const [x1, y1, x2, y2] = (() => {
        const aRight = a.x + a.w, bLeft = b.x;
        if (aRight <= bLeft) return [aRight, a.y + a.h / 2, bLeft, b.y + b.h / 2];
        return [a.x + a.w / 2, a.y, b.x + b.w / 2, b.y + b.h];
      })();
      const mx = (x1 + x2) / 2;
      parts.push(`<path d="M${x1},${y1} C${mx},${y1} ${mx},${y2} ${x2},${y2}" fill="none" stroke="${a.color}" stroke-opacity="0.42" stroke-width="1.3"/>`);
    }
  }

  for (const h of headers) {
    parts.push(`<text x="${h.x}" y="${h.y}" fill="${h.color}" font-size="13" font-weight="700" letter-spacing=".4">${escapeXml(h.text)}</text>`);
  }

  for (const t of tables) {
    const p = pos.get(t.name);
    if (!p) continue;
    parts.push(`<g filter="url(#sh)">`);
    parts.push(`<rect x="${p.x}" y="${p.y}" width="${p.w}" height="${p.h}" rx="8" fill="#111c31" stroke="${p.color}" stroke-width="1.6"/>`);
    parts.push(`<path d="M${p.x},${p.y + HDR} h${p.w}" stroke="${p.color}" stroke-opacity=".45"/>`);
    parts.push(`<rect x="${p.x}" y="${p.y}" width="${p.w}" height="${HDR}" rx="8" fill="${p.color}" fill-opacity=".16"/>`);
    parts.push(`<text x="${p.x + 12}" y="${p.y + 22}" fill="#eaf2ff" font-size="14" font-weight="700">${escapeXml(t.name)}</text>`);
    parts.push(`<text x="${p.x + p.w - 12}" y="${p.y + 22}" fill="${p.color}" font-size="10.5" text-anchor="end">${t.rows} filas</text>`);
    let cy = p.y + HDR + 14;
    for (const c of t.columns) {
      const isPk = t.pk?.includes(c.name);
      const isFk = (t.fks ?? []).some((f) => f.column === c.name);
      parts.push(`<text x="${p.x + 10}" y="${cy}" fill="${isPk ? "#fbbf24" : isFk ? "#7dd3fc" : "#c3cfdf"}" font-size="10.5" font-weight="${isPk ? 700 : 400}">${isPk ? "PK" : isFk ? "FK" : "  "}</text>`);
      parts.push(`<text x="${p.x + 34}" y="${cy}" fill="#dbe6f5" font-size="11">${escapeXml(c.name)}</text>`);
      parts.push(`<text x="${p.x + p.w - 10}" y="${cy}" fill="#7c8aa5" font-size="9.5" text-anchor="end">${escapeXml(c.type.replace("character varying", "varchar"))}</text>`);
      cy += LIN;
    }
    parts.push(`</g>`);
  }
  parts.push(`</svg>`);
  return parts.join("\n");
}

const escapeXml = (s) => String(s).replace(/[<>&'"]/g, (ch) => ({ "<": "&lt;", ">": "&gt;", "&": "&amp;", "'": "&apos;", '"': "&quot;" }[ch]));

/* ------------------------------ main ------------------------------ */
const subtitle = `Base ${doc.database} · PostgreSQL ${doc.server_version} · ${doc.tables.length} tablas · generado ${String(doc.generated_at).slice(0, 19)}`;

for (const m of MODULES) {
  const list = m.tables.map((n) => byName.get(n)).filter(Boolean);
  if (!list.length) continue;
  writeFileSync(join(OUT, "modules", `${m.id}.mermaid`), mermaid(list, `${m.name} — ADO-FINAL`));
  writeFileSync(join(OUT, "modules", `${m.id}.svg`), svg(list, m.name, subtitle));
}
writeFileSync(join(OUT, "ado_full.mermaid"), mermaid(doc.tables, "ADO-FINAL — 30 tablas / 7 módulos"));
writeFileSync(join(OUT, "ado_full.dbml"), dbml(doc.tables));
writeFileSync(join(OUT, "ado_full.svg"), svg(doc.tables, "ADO-FINAL — Modelo relacional completo", subtitle));

const rsvg = (args) => {
  try { execFileSync("rsvg-convert", args, { stdio: "pipe" }); return true; }
  catch (e) { console.warn("rsvg-convert falló:", e.message); return false; }
};
rsvg([join(OUT, "ado_full.svg"), "-o", join(OUT, "ado_full.png"), "--zoom", "1.35"]);
rsvg([join(OUT, "ado_full.svg"), "-o", join(OUT, "ado_full.pdf"), "-f", "pdf"]);
rsvg([join(OUT, "modules", "m1.svg"), "-o", join(OUT, "modules", "m1.png")]);

/* JSON para React Flow: nodos posicionados por módulo, aristas desde FKs reales. */
const nodes = [];
const rfEdges = [];
const modY = new Map();
for (const t of doc.tables) {
  const m = moduleOf.get(t.name) ?? MODULES.at(-1);
  const col = MODULES.findIndex((x) => x.id === m.id);
  const alto = 52 + t.columns.length * 19; // alto real aproximado del nodo en pantalla
  const y = modY.get(m.id) ?? 0;
  modY.set(m.id, y + alto + 26);
  nodes.push({
    id: t.name,
    type: "tableNode",
    position: { x: col * 340, y },
    data: {
      label: t.name,
      module: m.name,
      color: m.color,
      rows: t.rows,
      pk: t.pk ?? [],
      fkColumns: (t.fks ?? []).map((f) => f.column),
      columns: t.columns.map((c) => ({ name: c.name, type: c.type, notNull: c.notNull, default: c.default })),
      fks: t.fks ?? [],
      checks: t.checks ?? [],
      uniques: t.uniques ?? [],
      indexes: t.indexes ?? [],
      excludes: t.excludes ?? [],
    },
  });
  for (const fk of t.fks ?? []) {
    if (!byName.has(fk.refTable)) continue;
    rfEdges.push({
      id: `${t.name}.${fk.column}->${fk.refTable}`,
      source: t.name,
      target: fk.refTable,
      animated: false,
      style: { stroke: m.color, strokeWidth: 1.6, opacity: 0.65 },
      label: `${fk.column} → ${fk.refColumn}`,
      data: { column: fk.column },
    });
  }
}
writeFileSync(join(ROOT, "backend", "public", "erd.json"), JSON.stringify({
  generatedAt: doc.generated_at,
  database: doc.database,
  serverVersion: doc.server_version,
  modules: MODULES.map((m) => ({ id: m.id, name: m.name, color: m.color, tables: m.tables })),
  nodes,
  edges: rfEdges,
}, null, 2));

console.log(`ERD generado: ${doc.tables.length} tablas, ${rfEdges.length} relaciones`);
console.log("  docs/erd/ado_full.mermaid | .dbml | .svg | .png | .pdf");
console.log("  docs/erd/modules/*.mermaid");
console.log("  backend/public/erd.json (React Flow)");
