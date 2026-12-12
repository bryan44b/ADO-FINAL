import { useEffect, useMemo, useState } from "react";
import { api, fmt } from "../api";

export default function Explorer() {
  const [tablas, setTablas] = useState<any[]>([]);
  const [tabla, setTabla] = useState<string>("");
  const [datos, setDatos] = useState<any>(null);
  const [offset, setOffset] = useState(0);
  const [filtro, setFiltro] = useState("");
  const [error, setError] = useState<string | null>(null);
  const limite = 50;

  useEffect(() => {
    api.tables().then((r) => {
      setTablas(r.data);
      if (r.data.length && !tabla) setTabla(r.data[0].tabla);
    }).catch((e) => setError(String(e)));
  }, []);

  useEffect(() => {
    if (!tabla) return;
    api.rows(tabla, limite, offset)
      .then(setDatos)
      .catch((e) => setError(String(e)));
  }, [tabla, offset]);

  const lista = useMemo(
    () => tablas.filter((t) => t.tabla.includes(filtro.toLowerCase())),
    [tablas, filtro],
  );
  const columnas = datos?.columnas ?? [];

  return (
    <div className="explorer">
      <aside className="explorer__side">
        <input className="input" placeholder="Filtrar tablas…" value={filtro} onChange={(e) => setFiltro(e.target.value)} />
        <div className="explorer__list">
          {lista.map((t) => (
            <button
              key={t.tabla}
              className={`table-item ${tabla === t.tabla ? "is-active" : ""}`}
              onClick={() => { setTabla(t.tabla); setOffset(0); }}
            >
              <span className="table-item__name">{t.tabla}</span>
              <span className="table-item__rows">{fmt(t.filas)}</span>
              <span className="table-item__size">{t.tamano}</span>
            </button>
          ))}
        </div>
      </aside>

      <section className="explorer__main">
        {error && <div className="panel-error">{error}</div>}
        {datos && (
          <>
            <header className="explorer__head">
              <div>
                <h2>{datos.tabla}</h2>
                <span className="muted">{columnas.length} columnas · PK: {datos.pk ?? "sin PK"}</span>
              </div>
              <div className="pager">
                <button className="btn-ghost" disabled={offset === 0} onClick={() => setOffset(Math.max(0, offset - limite))}>← Anterior</button>
                <span className="muted">filas {offset + 1}–{offset + datos.data.length}</span>
                <button className="btn-ghost" disabled={datos.data.length < limite} onClick={() => setOffset(offset + limite)}>Siguiente →</button>
              </div>
            </header>
            <div className="table-scroll">
              <table className="data-table">
                <thead>
                  <tr>{columnas.map((c: any) => <th key={c.columna} title={`${c.tipo}${c.no_nulo ? " NOT NULL" : ""}`}>{c.columna}</th>)}</tr>
                </thead>
                <tbody>
                  {datos.data.map((row: any, i: number) => (
                    <tr key={i}>
                      {columnas.map((c: any) => (
                        <td key={c.columna}>{renderValor(row[c.columna])}</td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </>
        )}
      </section>
    </div>
  );
}

function renderValor(v: unknown) {
  if (v === null || v === undefined) return <span className="null">NULL</span>;
  if (typeof v === "boolean") return <span className={v ? "bool-t" : "bool-f"}>{String(v)}</span>;
  const s = String(v);
  return s.length > 80 ? <span title={s}>{s.slice(0, 80)}…</span> : s;
}
