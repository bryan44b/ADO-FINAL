import { useEffect, useState } from "react";
import { fmt, money } from "../api";

type Par = { origen_id: number; destino_id: number; origen: string; destino: string; corridas: number };

export default function Sale() {
  const [pares, setPares] = useState<Par[]>([]);
  const [par, setPar] = useState<Par | null>(null);
  const [corridas, setCorridas] = useState<any[]>([]);
  const [corrida, setCorrida] = useState<any>(null);
  const [asientos, setAsientos] = useState<any[]>([]);
  const [asiento, setAsiento] = useState<number | null>(null);
  const [clienteId, setClienteId] = useState(1);
  const [nombre, setNombre] = useState("Ana");
  const [apellidos, setApellidos] = useState("Prueba Local");
  const [tipoTarifa, setTipoTarifa] = useState(1);
  const [categoria, setCategoria] = useState(1);
  const [tipos, setTipos] = useState<any[]>([]);
  const [cats, setCats] = useState<any[]>([]);
  const [reserva, setReserva] = useState<any>(null);
  const [boleto, setBoleto] = useState<string | null>(null);
  const [mensaje, setMensaje] = useState<string | null>(null);

  useEffect(() => {
    fetch("/api/pares").then((r) => r.json()).then((r) => { setPares(r.data); setPar(r.data[0] ?? null); });
    fetch("/api/tipos-tarifa").then((r) => r.json()).then((r) => setTipos(r.data));
    fetch("/api/categorias").then((r) => r.json()).then((r) => setCats(r.data));
  }, []);

  useEffect(() => {
    if (!par) return;
    setCorridas([]); setCorrida(null); setAsientos([]); setReserva(null); setBoleto(null);
    fetch(`/api/corridas?origen=${par.origen_id}&destino=${par.destino_id}&limite=8`)
      .then((r) => r.json()).then((r) => setCorridas(r.data));
  }, [par]);

  useEffect(() => {
    if (!corrida || !par) return;
    fetch(`/api/corridas/${corrida.corrida_id}/asientos?origen=${par.origen_id}&destino=${par.destino_id}`)
      .then((r) => r.json()).then((r) => setAsientos(r.asientos));
  }, [corrida, par]);

  const reservar = async () => {
    if (!par || !corrida || !asiento) return;
    setMensaje(null);
    const res = await fetch("/api/reservaciones", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        cliente_id: clienteId, corrida_id: corrida.corrida_id,
        origen_id: par.origen_id, destino_id: par.destino_id, canal_venta: "web",
        pasajeros: [{ nombre, apellidos, tipo_tarifa_id: tipoTarifa, categoria_id: categoria, asiento_id: asiento }],
      }),
    });
    const body = await res.json();
    if (!res.ok) { setMensaje(body?.error?.message ?? "Error al reservar"); return; }
    setReserva(body);
    setMensaje(`Reservación ${body.clave_reservacion} creada. Total ${money(body.total)}. Bloqueo temporal de ${body.expira_en}.`);
  };

  const pagar = async () => {
    if (!reserva) return;
    const res = await fetch("/api/pagos", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ reservacion_id: reserva.reservacion_id, metodo_pago: "efectivo", referencia: `WEB-${reserva.reservacion_id}` }),
    });
    const body = await res.json();
    if (!res.ok) { setMensaje(body?.error?.message ?? "Error al pagar"); return; }
    setBoleto(body.boletos?.[0] ?? null);
    setMensaje(`Pago aprobado. Boleto emitido: ${body.boletos?.join(", ")}`);
    if (corrida && par) {
      const r = await fetch(`/api/corridas/${corrida.corrida_id}/asientos?origen=${par.origen_id}&destino=${par.destino_id}`).then((x) => x.json());
      setAsientos(r.asientos);
    }
  };

  return (
    <div className="sale">
      <div className="sale__row">
        <label>
          Trayecto
          <select className="input" value={par ? `${par.origen_id}-${par.destino_id}` : ""} onChange={(e) => {
            const [o, d] = e.target.value.split("-").map(Number);
            setPar(pares.find((p) => p.origen_id === o && p.destino_id === d) ?? null);
          }}>
            {pares.map((p) => (
              <option key={`${p.origen_id}-${p.destino_id}`} value={`${p.origen_id}-${p.destino_id}`}>
                {p.origen} → {p.destino} ({p.corridas})
              </option>
            ))}
          </select>
        </label>
        <label>
          Cliente
          <input className="input" type="number" value={clienteId} onChange={(e) => setClienteId(Number(e.target.value))} />
        </label>
        <label>
          Nombre pasajero
          <input className="input" value={nombre} onChange={(e) => setNombre(e.target.value)} />
        </label>
        <label>
          Apellidos
          <input className="input" value={apellidos} onChange={(e) => setApellidos(e.target.value)} />
        </label>
        <label>
          Tipo de tarifa
          <select className="input" value={tipoTarifa} onChange={(e) => setTipoTarifa(Number(e.target.value))}>
            {tipos.map((t) => <option key={t.tipo_tarifa_id} value={t.tipo_tarifa_id}>{t.nombre}</option>)}
          </select>
        </label>
        <label>
          Categoría
          <select className="input" value={categoria} onChange={(e) => setCategoria(Number(e.target.value))}>
            {cats.map((c) => <option key={c.categoria_id} value={c.categoria_id}>{c.nombre}</option>)}
          </select>
        </label>
      </div>

      <section className="card">
        <h3>1 · Corridas disponibles</h3>
        <div className="corridas">
          {corridas.map((c) => (
            <button key={c.corrida_id} className={`corrida ${corrida?.corrida_id === c.corrida_id ? "is-active" : ""}`} onClick={() => setCorrida(c)}>
              <strong>{String(c.fecha_hora_salida).slice(5, 16)}</strong>
              <span>{c.marca} · {c.clase_servicio}</span>
              <span className="muted">{c.asientos_libres}/{c.asientos} asientos libres</span>
            </button>
          ))}
          {corridas.length === 0 && <p className="muted">Selecciona un trayecto con corridas futuras.</p>}
        </div>
      </section>

      {corrida && (
        <section className="card">
          <h3>2 · Elige asiento ({asientos.filter((a) => a.libre).length} libres)</h3>
          <div className="seats">
            {asientos.map((a) => (
              <button
                key={a.asiento_id}
                className={`seat ${a.libre ? "is-free" : a.estado === "vendido" ? "is-sold" : "is-held"} ${asiento === a.asiento_id ? "is-selected" : ""}`}
                disabled={!a.libre}
                onClick={() => setAsiento(a.asiento_id)}
                title={`${a.numero_asiento} · ${a.estado}`}
              >
                {a.numero_asiento}
              </button>
            ))}
          </div>
        </section>
      )}

      {corrida && (
        <section className="card">
          <h3>3 · Reserva y pago</h3>
          <div className="sale__actions">
            <button className="btn-primary" onClick={reservar} disabled={!asiento}>Reservar asiento {asientos.find((a) => a.asiento_id === asiento)?.numero_asiento ?? ""}</button>
            <button className="btn-secondary" onClick={pagar} disabled={!reserva}>Pagar reservación</button>
          </div>
          {mensaje && <p className="notice">{mensaje}</p>}
          {reserva && <pre className="json">{JSON.stringify(reserva, null, 2)}</pre>}
          {boleto && <p className="notice">Boleto: <a href={`/api/boletos/${boleto}`} target="_blank" rel="noreferrer">{boleto}</a></p>}
        </section>
      )}
    </div>
  );
}
