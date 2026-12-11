import { useState } from "react";
import { api, fmt } from "../api";

const EJEMPLOS: Array<{ label: string; sql: string }> = [
  {
    label: "Corridas con más asientos libres",
    sql: `SELECT o.corrida_id, o.fecha_hora_salida, o.ruta, o.origen, o.destino,
       count(DISTINCT s.asiento_id) FILTER (WHERE d.estado = 'libre') AS libres
  FROM vw_oferta o
  JOIN asiento s ON s.corrida_id = o.corrida_id
  JOIN disponibilidad d ON d.asiento_id = s.asiento_id
 WHERE o.fecha_hora_salida > now()
 GROUP BY 1,2,3,4,5
 ORDER BY libres DESC
 LIMIT 20;`,
  },
  {
    label: "Ingresos por día",
    sql: `SELECT dia, metodo_pago, pagos, monto
  FROM vw_ingresos_diarios
 ORDER BY dia DESC
 LIMIT 30;`,
  },
  {
    label: "Monederos con más movimiento",
    sql: `SELECT cliente_id, saldo_actual, abonos, cargos, fecha_vigencia
  FROM vw_monedero
 ORDER BY (abonos + cargos) DESC
 LIMIT 25;`,
  },
  {
    label: "Tarifas vigentes",
    sql: `SELECT t.tarifa_id, tor.nombre AS origen, tde.nombre AS destino,
       m.nombre AS marca, t.precio_base, t.vigencia_inicio, t.vigencia_fin
  FROM tarifa t
  JOIN terminal tor ON tor.terminal_id = t.terminal_origen_id
  JOIN terminal tde ON tde.terminal_id = t.terminal_destino_id
  JOIN marca m ON m.marca_id = t.marca_id
 WHERE current_date BETWEEN t.vigencia_inicio AND t.vigencia_fin
 ORDER BY t.precio_base DESC
 LIMIT 25;`,
  },
];

export default function SqlConsole() {
  const [sql, setSql] = useState(EJEMPLOS[0].sql);
  const [res, setRes] = useState<any>(null);
  const [error, setError] = useState<string | null>(null);
  const [cargando, setCargando] = useState(false);

  const ejecutar = async () => {
    setCargando(true); setError(null); setRes(null);
    try {
      setRes(await api.sql(sql));
    } catch (e) {
      setError(String(e instanceof Error ? e.message : e));
    } finally {
      setCargando(false);
    }
  };

  return (
    <div className="console">
      <div className="console__examples">
        <span className="muted">Ejemplos:</span>
        {EJEMPLOS.map((e) => (
          <button key={e.label} className="chip" onClick={() => setSql(e.sql)}>{e.label}</button>
        ))}
      </div>
      <textarea
        className="console__editor"
        value={sql}
        onChange={(e) => setSql(e.target.value)}
        spellCheck={false}
        rows={10}
      />
      <div className="console__actions">
        <button className="btn-primary" onClick={ejecutar} disabled={cargando}>
          {cargando ? "Ejecutando…" : "▶ Ejecutar consulta"}
        </button>
        <span className="muted">Solo lectura · una sentencia · timeout 5 s · máx. 500 filas</span>
      </div>
      {error && <div className="panel-error">{error}</div>}
      {res && (
        <>
          <div className="console__meta">
            {fmt(res.filas)} filas · {res.duracion_ms} ms
          </div>
          <div className="table-scroll">
            <table className="data-table">
              <thead><tr>{res.columnas.map((c: string) => <th key={c}>{c}</th>)}</tr></thead>
              <tbody>
                {res.data.map((row: any, i: number) => (
                  <tr key={i}>{res.columnas.map((c: string) => <td key={c}>{row[c] === null ? <span className="null">NULL</span> : String(row[c])}</td>)}</tr>
                ))}
              </tbody>
            </table>
          </div>
        </>
      )}
    </div>
  );
}
