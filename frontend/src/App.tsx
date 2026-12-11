import { useEffect, useState } from "react";
import Diagram from "./components/Diagram";
import Sale from "./components/Sale";
import Explorer from "./components/Explorer";
import Reports from "./components/Reports";
import SqlConsole from "./components/SqlConsole";
import { api, fmt, money } from "./api";

type Tab = "diagrama" | "venta" | "tablas" | "reportes" | "sql";

const TABS: Array<{ id: Tab; label: string; hint: string }> = [
  { id: "diagrama", label: "Diagrama ER", hint: "30 tablas · relaciones reales" },
  { id: "venta", label: "Venta", hint: "reserva → pago → boleto" },
  { id: "tablas", label: "Explorador", hint: "datos en vivo" },
  { id: "reportes", label: "Reportes", hint: "KPIs y ocupación" },
  { id: "sql", label: "Consola SQL", hint: "solo lectura" },
];

export default function App() {
  const inicial = (): Tab => {
    const h = window.location.hash.replace("#", "") as Tab;
    return ["diagrama", "venta", "tablas", "reportes", "sql"].includes(h) ? h : "diagrama";
  };
  const [tab, setTabState] = useState<Tab>(inicial);
  const setTab = (t: Tab) => {
    setTabState(t);
    window.history.replaceState(null, "", `#${t}`);
  };
  const [meta, setMeta] = useState<any>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api.meta().then(setMeta).catch((e) => setError(String(e)));
  }, []);

  return (
    <div className="app">
      <header className="topbar">
        <div className="brand">
          <div className="brand__mark">ADO</div>
          <div>
            <div className="brand__title">ADO-FINAL · Consola de datos</div>
            <div className="brand__sub">PostgreSQL 18 · 30 tablas · 7 módulos · 0 triggers</div>
          </div>
        </div>
        <nav className="tabs">
          {TABS.map((t) => (
            <button key={t.id} className={`tab ${tab === t.id ? "is-active" : ""}`} onClick={() => setTab(t.id)} title={t.hint}>
              {t.label}
            </button>
          ))}
          <a className="tab tab--link" href="/docs" target="_blank" rel="noreferrer">API ↗</a>
        </nav>
      </header>

      {meta && (
        <div className="metastrip">
          <Stat label="Tablas" value={fmt(meta.tablas)} />
          <Stat label="Índices" value={fmt(meta.indices)} />
          <Stat label="Clientes" value={fmt(meta.clientes)} />
          <Stat label="Corridas" value={fmt(meta.corridas)} />
          <Stat label="Asientos" value={fmt(meta.asientos)} />
          <Stat label="Boletos" value={fmt(meta.boletos)} />
          <Stat label="Ingresos" value={money(meta.ingresos)} tone="#34d399" />
          <Stat label="Base" value={meta.tamano} />
          <span className={`status ${error ? "status--bad" : "status--ok"}`}>{error ? "API sin conexión" : `API v${meta.api_version} · ${meta.zona_horaria}`}</span>
        </div>
      )}

      <main className="content">
        {tab === "diagrama" && <Diagram />}
        {tab === "venta" && <Sale />}
        {tab === "tablas" && <Explorer />}
        {tab === "reportes" && <Reports />}
        {tab === "sql" && <SqlConsole />}
      </main>

      <footer className="footer">
        <span>Esquema generado desde pg_catalog · {meta ? String(meta.base) : "ado_final"}</span>
        <span>DBeaver: 127.0.0.1:{meta ? "" : ""}5435 · API: /docs · Docs: docs/DOCUMENTATION_INDEX.md</span>
      </footer>
    </div>
  );
}

function Stat({ label, value, tone }: { label: string; value: string; tone?: string }) {
  return (
    <div className="stat">
      <span className="stat__value" style={tone ? { color: tone } : undefined}>{value}</span>
      <span className="stat__label">{label}</span>
    </div>
  );
}
