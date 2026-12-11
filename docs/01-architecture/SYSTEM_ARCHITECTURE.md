# Arquitectura del sistema — ADO-FINAL

> Vista **AS-IS** (lo implementado y verificado) y **TO-BE** (lo propuesto y aún no construido).
> No se presenta ningún componente no implementado como existente.

## 1. Contexto (C4 nivel 1)

```mermaid
flowchart TB
  Pasajero[Pasajero] -->|compra| Consola[Consola de datos]
  Taquillero[Taquillero] -->|consulta y venta| Consola
  DBA[DBA / Analista] -->|administra| DBeaver[DBeaver Community]
  Admin[Administrador] -->|reportes| Consola
  Consola --> Sistema[ADO-FINAL]
  DBeaver --> Sistema
  Sistema --> PG[(PostgreSQL 18)]
```

## 2. Contenedores (C4 nivel 2)

```mermaid
flowchart LR
  subgraph Host[Arch Linux / Omarchy]
    W[Consola web<br/>React 19 + Vite + React Flow]
    A[API REST<br/>Fastify + TypeScript]
    S[Scripts Bash<br/>setup/load/backup/restore]
    DB[DBeaver 26.2]
  end
  subgraph Docker[Docker Compose]
    PG[(postgres:18<br/>127.0.0.1:5435)]
    V[(volumen ado_pgdata)]
  end
  W -->|fetch /api| A
  A -->|pg pool| PG
  A -->|estáticos /app| W
  DB -->|JDBC| PG
  S -->|psql / pg_dump| PG
  PG --- V
```

| Contenedor | Tecnología | Responsabilidad |
|---|---|---|
| Consola web | React 19, Vite 6, `@xyflow/react` | Diagrama ER interactivo, explorador, reportes, consola SQL, venta |
| API REST | Fastify 5, `pg`, Zod | Reglas de negocio, transacciones, validación, OpenAPI |
| PostgreSQL | Imagen oficial `postgres:18` | Persistencia, integridad declarativa |
| Scripts | Bash (`set -Eeuo pipefail`) | Ciclo de vida, carga, respaldo, verificación |
| DBeaver | Cliente JDBC | Administración gráfica y diagramas ER |

## 3. Componentes de la API (C4 nivel 3)

```mermaid
flowchart TB
  subgraph API[backend/src]
    APP[app.ts<br/>plugins, errores, auth]
    CAT[routes/catalog.ts<br/>catálogo y oferta]
    BOOK[routes/booking.ts<br/>reserva, pago, boleto]
    ACC[routes/account.ts<br/>historial, monedero, factura]
    ADM[routes/admin.ts<br/>reportes, explorador, SQL]
    SVC[services/booking.ts<br/>transacciones]
    CFG[config.ts]
    DB[db.ts<br/>pool + withTransaction]
  end
  BOOK --> SVC
  SVC --> DB
  CAT --> DB
  ACC --> DB
  ADM --> DB
  APP --> CAT
  APP --> BOOK
  APP --> ACC
  APP --> ADM
  CFG --> DB
```

## 4. Flujo transaccional (secuencia)

```mermaid
sequenceDiagram
  actor C as Cliente
  participant API as API
  participant PG as PostgreSQL
  C->>API: POST /api/reservaciones
  API->>PG: BEGIN
  API->>PG: SELECT disponibilidad … FOR UPDATE
  PG-->>API: filas bloqueadas
  API->>PG: tarifa vigente FOR SHARE
  API->>PG: INSERT carrito + detalles + detalle_disponibilidad
  API->>PG: UPDATE disponibilidad → bloqueado (expira)
  API->>PG: COMMIT
  API-->>C: 201 {reservacion_id, expira_en, total}
  C->>API: POST /api/pagos {referencia}
  API->>PG: BEGIN
  API->>PG: idempotencia por (reservacion_id, referencia)
  API->>PG: UPDATE disponibilidad → vendido
  API->>PG: INSERT pago + boletos
  API->>PG: COMMIT
  API-->>C: 200 {boletos}
```

## 5. Máquina de estados

```mermaid
stateDiagram-v2
  [*] --> pendiente: crear reservación
  pendiente --> pagado: pago aprobado
  pendiente --> expirado: expira_en < now()
  pendiente --> cancelado: cancelación total
  pagado --> cancelado: cancelar todos los boletos
  expirado --> [*]
```

Estados de boleto: `vigente → usado | cancelado | cambiado`.
Estados de pago: `pendiente → aprobado | rechazado`, `aprobado → reembolsado`.

## 6. Despliegue local

```mermaid
flowchart LR
  subgraph Loopback[127.0.0.1]
    P5435[5435 PostgreSQL Docker]
    P8090[8090 API + /app + /docs]
    P5432[5432 clúster nativo del host<br/>NO modificado]
  end
  Usuario --> P8090
  Usuario --> P5435
```

## 7. AS-IS vs TO-BE

| Área | AS-IS (verificado) | TO-BE (propuesto) |
|---|---|---|
| Persistencia | PostgreSQL 18 local en Docker, volumen persistente | Réplica de lectura y respaldos automatizados |
| Integridad | Restricciones nativas + transacciones del backend | Igual, más job de cupos y expiraciones |
| API | Fastify con validación, rate limit y OpenAPI | Autenticación JWT/Argon2id, roles por endpoint |
| Observabilidad | Logs estructurados con `request_id`, `pg_stat_statements` | Trazas distribuidas y métricas Prometheus |
| Facturación | Simulada, marcada como no fiscal | Integración con PAC autorizado |
| Seguridad | Roles de mínimo privilegio, solo loopback | TLS, `pg_hba` por red, rotación de secretos |

## 8. Restricciones de diseño

- **Sin triggers ni funciones:** toda regla vive en restricciones declarativas o en la transacción.
- **Compatibilidad:** no se alteró ninguna de las 30 tablas originales; las migraciones son aditivas.
- **Secretos fuera del repositorio:** `~/.config/ado/ado.env` con permisos `600`.
