import { Handle, Position, type NodeProps } from "@xyflow/react";
import { fmt } from "../api";

type Data = {
  label: string;
  module: string;
  color: string;
  rows: number;
  pk: string[];
  fkColumns: string[];
  columns: Array<{ name: string; type: string; notNull: boolean }>;
};

export default function TableNode({ data, selected }: NodeProps) {
  const d = data as unknown as Data;
  return (
    <div
      className={`tnode ${selected ? "tnode--selected" : ""}`}
      style={{ borderColor: d.color, boxShadow: selected ? `0 0 0 2px ${d.color}, 0 12px 32px rgba(0,0,0,.45)` : undefined }}
    >
      <Handle type="target" position={Position.Left} style={{ background: d.color }} />
      <Handle type="source" position={Position.Right} style={{ background: d.color }} />
      <div className="tnode__head" style={{ background: `${d.color}22`, borderBottomColor: `${d.color}66` }}>
        <span className="tnode__name">{d.label}</span>
        <span className="tnode__rows" style={{ color: d.color }}>{fmt(d.rows)}</span>
      </div>
      <div className="tnode__cols">
        {d.columns.map((c) => {
          const isPk = d.pk.includes(c.name);
          const isFk = d.fkColumns.includes(c.name);
          return (
            <div className="tnode__col" key={c.name}>
              <span className={`tnode__badge ${isPk ? "is-pk" : isFk ? "is-fk" : ""}`}>{isPk ? "PK" : isFk ? "FK" : ""}</span>
              <span className="tnode__colname">{c.name}</span>
              <span className="tnode__type">{c.type.replace("character varying", "varchar").replace("timestamp without time zone", "timestamp")}</span>
            </div>
          );
        })}
      </div>
    </div>
  );
}
