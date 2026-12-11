import { useEffect, useState } from "react";
import { api, fmt, money } from "../api";

export default function Reports() {
  const [data, setData] = useState<any>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api.reportes().then(setData).catch((e) => setError(String(e)));
  }, []);

  if (error) return <div className="panel-error">{error}</div>;
  if (!data) return <div className="loading">Calculando reportes desde PostgreSQL…</div>;

  const r = data.resumen;
  const maxDia = Math.max(1, ...data.ventas_por_dia.map((d: any) => Number(d.monto)));
  const maxMetodo = Math.max(1, ...data.por_metodo.map((d: any) => Number(d.monto)));

  return (
    <div className="reports">
      <div className="kpis">
        <Kpi label="Ingresos aprobados" value={money(r.ingresos_totales)} tone="#34d399" />
        <Kpi label="Pagos aprobados" value={fmt(r.pagos_aprobados)} tone="#60a5fa" />
        <Kpi label="Boletos vigentes" value={fmt(r.boletos_vigentes)} tone="#fbbf24" />
        <Kpi label="Cancelaciones" value={fmt(r.boletos_cancelados)} tone="#f87171" />
        <Kpi label="Reembolsos" value={money(r.reembolsos)} tone="#f472b6" />
        <Kpi label="Saldo en monederos" value={money(r.saldo_monedero)} tone="#a78bfa" />
      </div>

      <div className="grid-2">
        <section className="card">
          <h3>Ingresos últimos 30 días</h3>
          <div className="bars">
            {data.ventas_por_dia.length === 0 && <p className="muted">Sin movimientos en el periodo.</p>}
            {data.ventas_por_dia.map((d: any) => (
              <div className="bar-row" key={d.dia}>
                <span className="bar-label">{String(d.dia).slice(5)}</span>
                <div className="bar-track">
                  <div className="bar-fill" style={{ width: `${(Number(d.monto) / maxDia) * 100}%`, background: "#60a5fa" }} />
                </div>
                <span className="bar-value">{money(d.monto)}</span>
              </div>
            ))}
          </div>
        </section>

        <section className="card">
          <h3>Ingresos por método de pago</h3>
          <div className="bars">
            {data.por_metodo.map((d: any) => (
              <div className="bar-row" key={d.metodo_pago}>
                <span className="bar-label">{d.metodo_pago}</span>
                <div className="bar-track">
                  <div className="bar-fill" style={{ width: `${(Number(d.monto) / maxMetodo) * 100}%`, background: "#34d399" }} />
                </div>
                <span className="bar-value">{money(d.monto)}</span>
              </div>
            ))}
          </div>
        </section>
      </div>

      <div className="grid-2">
        <section className="card">
          <h3>Rutas con más ingresos</h3>
          <table className="data-table data-table--compact">
            <thead><tr><th>Ruta</th><th>Boletos</th><th>Ingresos</th></tr></thead>
            <tbody>
              {data.top_rutas.map((r: any) => (
                <tr key={r.ruta}><td>{r.ruta}</td><td>{fmt(r.boletos)}</td><td>{money(r.ingresos)}</td></tr>
              ))}
            </tbody>
          </table>
        </section>

        <section className="card">
          <h3>Ocupación próxima por corrida</h3>
          <table className="data-table data-table--compact">
            <thead><tr><th>Corrida</th><th>Ruta</th><th>Vendidos</th><th>%</th></tr></thead>
            <tbody>
              {data.ocupacion.map((o: any) => (
                <tr key={o.corrida_id}>
                  <td>{o.corrida_id}</td>
                  <td>{o.ruta}</td>
                  <td>{o.asientos_vendidos}/{o.asientos_total}</td>
                  <td><span className="badge badge--ocp">{o.ocupacion_pct ?? 0}%</span></td>
                </tr>
              ))}
            </tbody>
          </table>
        </section>
      </div>

      <section className="card">
        <h3>Cancelaciones por mes</h3>
        <table className="data-table data-table--compact">
          <thead><tr><th>Mes</th><th>Cancelaciones</th><th>Monto</th></tr></thead>
          <tbody>
            {data.cancelaciones.map((c: any) => (
              <tr key={c.mes}><td>{String(c.mes).slice(0, 7)}</td><td>{fmt(c.cancelaciones)}</td><td>{money(c.monto)}</td></tr>
            ))}
          </tbody>
        </table>
      </section>
    </div>
  );
}

function Kpi({ label, value, tone }: { label: string; value: string; tone: string }) {
  return (
    <div className="kpi" style={{ borderTopColor: tone }}>
      <div className="kpi__value" style={{ color: tone }}>{value}</div>
      <div className="kpi__label">{label}</div>
    </div>
  );
}
