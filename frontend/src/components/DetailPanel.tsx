import { fmt, type SchemaNode } from "../api";

export default function DetailPanel({ nodo, onClose }: { nodo: SchemaNode; onClose: () => void }) {
  const d = nodo.data;
  return (
    <aside className="detail">
      <header className="detail__head" style={{ borderColor: d.color }}>
        <div>
          <div className="detail__module" style={{ color: d.color }}>{d.module}</div>
          <h2>{nodo.id}</h2>
          <div className="detail__meta">{fmt(d.rows)} registros · {d.columns.length} columnas</div>
        </div>
        <button className="btn-ghost" onClick={onClose} aria-label="Cerrar">✕</button>
      </header>

      <section className="detail__section">
        <h3>Columnas</h3>
        <table className="mini-table">
          <thead><tr><th>Columna</th><th>Tipo</th><th>Nulo</th></tr></thead>
          <tbody>
            {d.columns.map((c) => (
              <tr key={c.name}>
                <td>
                  {d.pk.includes(c.name) && <span className="tag tag--pk">PK</span>}
                  {d.fkColumns.includes(c.name) && <span className="tag tag--fk">FK</span>}
                  {c.name}
                </td>
                <td className="muted">{c.type}</td>
                <td className="muted">{c.notNull ? "NO" : "sí"}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </section>

      <section className="detail__section">
        <h3>Relaciones</h3>
        {d.fks.length === 0 && <p className="muted">Sin llaves foráneas salientes.</p>}
        <ul className="list">
          {d.fks.map((f) => (
            <li key={f.name}>
              <code>{f.column}</code> → <code>{f.refTable}.{f.refColumn}</code>
              <span className="badge">{f.onDelete}</span>
            </li>
          ))}
        </ul>
      </section>

      <section className="detail__section">
        <h3>Restricciones</h3>
        <ul className="list">
          {d.uniques.map((u) => <li key={u.name}><span className="badge badge--uq">UNIQUE</span> <code>{u.columns.join(", ")}</code></li>)}
          {d.excludes.map((e) => <li key={e.name}><span className="badge badge--ex">EXCLUDE</span> <code>{e.definition}</code></li>)}
          {d.checks.map((c) => <li key={c.name}><span className="badge badge--ck">CHECK</span> <code>{c.definition}</code></li>)}
          {d.uniques.length + d.excludes.length + d.checks.length === 0 && <li className="muted">Sin restricciones adicionales.</li>}
        </ul>
      </section>

      <section className="detail__section">
        <h3>Índices ({d.indexes.length})</h3>
        <ul className="list list--mono">
          {d.indexes.map((i) => <li key={i.name}>{i.name}</li>)}
        </ul>
      </section>
    </aside>
  );
}
