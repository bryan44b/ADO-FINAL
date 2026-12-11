import { useCallback, useEffect, useMemo, useState } from "react";
import {
  ReactFlow, Background, Controls, MiniMap,
  useNodesState, useEdgesState, MarkerType, type Node, type Edge,
} from "@xyflow/react";
import { api, fmt, type Schema, type SchemaNode } from "../api";
import TableNode from "./TableNode";
import DetailPanel from "./DetailPanel";

const nodeTypes = { tableNode: TableNode };

export default function Diagram() {
  const [schema, setSchema] = useState<Schema | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [nodes, setNodes, onNodesChange] = useNodesState<Node>([]);
  const [edges, setEdges, onEdgesChange] = useEdgesState<Edge>([]);
  const [modulo, setModulo] = useState<string>("todos");
  const [busqueda, setBusqueda] = useState("");
  const [seleccion, setSeleccion] = useState<SchemaNode | null>(null);
  const [verEtiquetas, setVerEtiquetas] = useState(false);

  useEffect(() => {
    api.schema()
      .then((s) => {
        setSchema(s);
        setNodes(s.nodes as unknown as Node[]);
        setEdges(
          s.edges.map((e) => ({
            ...e,
            type: "default",
            markerEnd: { type: MarkerType.ArrowClosed, width: 14, height: 14, color: "#8aa0c0" },
            style: { stroke: "#6f88ab", strokeWidth: 1.4, opacity: 0.55 },
            label: verEtiquetas ? e.label : undefined,
            labelStyle: { fill: "#cbd5e1", fontSize: 9 },
            labelBgStyle: { fill: "#0b1220", fillOpacity: 0.85 },
          })),
        );
      })
      .catch((e) => setError(String(e)));
  }, [setNodes, setEdges]);

  useEffect(() => {
    setEdges((eds) => eds.map((e) => ({ ...e, label: verEtiquetas ? e.label ?? `${e.data?.column}` : undefined })));
  }, [verEtiquetas, setEdges]);

  const visibles = useMemo(() => {
    if (!schema) return new Set<string>();
    const q = busqueda.trim().toLowerCase();
    const porModulo = modulo === "todos" ? null : new Set(
      schema.modules.find((m) => m.id === modulo)?.tables ?? [],
    );
    const set = new Set<string>();
    for (const n of schema.nodes) {
      const okModulo = !porModulo || porModulo.has(n.id);
      const okBusqueda = !q || n.id.includes(q) || n.data.columns.some((c) => c.name.includes(q));
      if (okModulo && okBusqueda) set.add(n.id);
    }
    return set;
  }, [schema, modulo, busqueda]);

  const nodosFiltrados = useMemo(
    () => nodes.map((n) => ({ ...n, hidden: !visibles.has(n.id) })),
    [nodes, visibles],
  );
  const aristasFiltradas = useMemo(
    () => edges.map((e) => ({ ...e, hidden: !(visibles.has(e.source) && visibles.has(e.target)) })),
    [edges, visibles],
  );

  const onNodeClick = useCallback(
    (_: unknown, node: Node) => {
      const original = schema?.nodes.find((n) => n.id === node.id) ?? null;
      setSeleccion(original);
    },
    [schema],
  );

  if (error) return <div className="panel-error">No se pudo cargar el esquema: {error}</div>;
  if (!schema) return <div className="loading">Leyendo metadatos de PostgreSQL…</div>;

  const totalRelaciones = schema.edges.length;
  const totalColumnas = schema.nodes.reduce((s, n) => s + n.data.columns.length, 0);

  return (
    <div className="diagram-wrap">
      <aside className="diagram-side">
        <div className="diagram-side__title">Modelo relacional</div>
        <div className="diagram-stats">
          <div><strong>{schema.nodes.length}</strong> tablas</div>
          <div><strong>{totalColumnas}</strong> columnas</div>
          <div><strong>{totalRelaciones}</strong> FKs</div>
          <div className="diagram-stats__muted">PostgreSQL {schema.serverVersion.split(" ")[0]}</div>
        </div>
        <input
          className="input"
          placeholder="Buscar tabla o columna…"
          value={busqueda}
          onChange={(e) => setBusqueda(e.target.value)}
        />
        <div className="chips">
          <button className={`chip ${modulo === "todos" ? "is-active" : ""}`} onClick={() => setModulo("todos")}>
            Todos
          </button>
          {schema.modules.map((m) => (
            <button
              key={m.id}
              className={`chip ${modulo === m.id ? "is-active" : ""}`}
              style={modulo === m.id ? { borderColor: m.color, color: m.color } : undefined}
              onClick={() => setModulo(m.id)}
              title={m.name}
            >
              {m.name.split("·")[0].trim()}
            </button>
          ))}
        </div>
        <label className="toggle">
          <input type="checkbox" checked={verEtiquetas} onChange={(e) => setVerEtiquetas(e.target.checked)} />
          Mostrar columnas de relación
        </label>
        <div className="diagram-legend">
          {schema.modules.map((m) => (
            <span key={m.id}><i style={{ background: m.color }} />{m.name}</span>
          ))}
        </div>
        <div className="diagram-side__hint">
          Haz clic en una tabla para ver columnas, llaves, restricciones e índices.
        </div>
      </aside>
      <div className="diagram-canvas">
        <ReactFlow
          nodes={nodosFiltrados}
          edges={aristasFiltradas}
          onNodesChange={onNodesChange}
          onEdgesChange={onEdgesChange}
          onNodeClick={onNodeClick}
          nodeTypes={nodeTypes}
          fitView
          fitViewOptions={{ padding: 0.08 }}
          minZoom={0.08}
          maxZoom={1.6}
          proOptions={{ hideAttribution: true }}
        >
          <Background color="#1c2b45" gap={22} size={1} />
          <Controls showInteractive={false} />
          <MiniMap
            pannable zoomable
            nodeColor={(n) => (n.data as any).color ?? "#475569"}
            maskColor="rgba(4,9,18,.78)"
            style={{ background: "#0b1220", width: 160, height: 110 }}
          />
        </ReactFlow>
      </div>
      {seleccion && <DetailPanel nodo={seleccion} onClose={() => setSeleccion(null)} />}
      <div className="diagram-hint">
        {visibles.size} de {schema.nodes.length} tablas visibles · {fmt(seleccion?.data.rows ?? 0)} registros en la seleccionada
      </div>
    </div>
  );
}
