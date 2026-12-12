export type SchemaColumn = {
  name: string;
  type: string;
  notNull: boolean;
  default: string | null;
};

export type SchemaNode = {
  id: string;
  position: { x: number; y: number };
  data: {
    label: string;
    module: string;
    color: string;
    rows: number;
    pk: string[];
    fkColumns: string[];
    columns: SchemaColumn[];
    fks: Array<{ name: string; column: string; refTable: string; refColumn: string; onDelete: string }>;
    checks: Array<{ name: string; definition: string }>;
    uniques: Array<{ name: string; columns: string[] }>;
    indexes: Array<{ name: string; definition: string }>;
    excludes: Array<{ name: string; definition: string }>;
  };
};

export type Schema = {
  generatedAt: string;
  database: string;
  serverVersion: string;
  modules: Array<{ id: string; name: string; color: string; tables: string[] }>;
  nodes: SchemaNode[];
  edges: Array<{
    id: string;
    source: string;
    target: string;
    label: string;
    data: { column: string };
    style?: Record<string, unknown>;
  }>;
};

const json = async <T,>(url: string): Promise<T> => {
  const res = await fetch(url);
  if (!res.ok) throw new Error(`${url} → HTTP ${res.status}`);
  return (await res.json()) as T;
};

export const api = {
  schema: () => json<Schema>("/erd.json"),
  meta: () => json<any>("/api/meta"),
  tables: () => json<{ total: number; data: any[] }>("/api/tablas"),
  rows: (table: string, limit = 100, offset = 0) =>
    json<any>(`/api/tablas/${table}?limite=${limit}&offset=${offset}`),
  reportes: () => json<any>("/api/admin/reportes"),
  sql: async (sql: string) => {
    const res = await fetch("/api/sql", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ sql }),
    });
    const body = await res.json();
    if (!res.ok) throw new Error(body?.error?.message ?? `HTTP ${res.status}`);
    return body;
  },
  corridas: (origen: number, destino: number) =>
    json<any>(`/api/corridas?origen=${origen}&destino=${destino}&limite=10`),
  terminales: () => json<any>("/api/terminales"),
};

export const fmt = (n: number | string | null | undefined): string => {
  const v = Number(n ?? 0);
  if (!Number.isFinite(v)) return "0";
  return v.toLocaleString("es-MX", { maximumFractionDigits: 2 });
};

export const money = (n: number | string | null | undefined): string =>
  Number(n ?? 0).toLocaleString("es-MX", { style: "currency", currency: "MXN", maximumFractionDigits: 2 });
