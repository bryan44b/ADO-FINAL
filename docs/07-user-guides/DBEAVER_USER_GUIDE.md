# Guía de DBeaver — ADO-FINAL LOCAL

> DBeaver Community 26.2.5 ya está instalado en este equipo y las conexiones están registradas.

## 1. Abrir

```bash
./scripts/open-dbeaver.sh
```

O abre DBeaver y localiza en el panel izquierdo:

- **ADO-FINAL LOCAL** — usuario `ado_admin`, lectura/escritura (administración).
- **ADO-FINAL READONLY** — usuario `ado_readonly`, solo `SELECT` (exploración segura).

## 2. Parámetros de conexión

| Campo | Valor |
|---|---|
| Driver | PostgreSQL |
| Host | `127.0.0.1` |
| Port | `5435` |
| Database | `ado_final` |
| Username | `ado_admin` (o `ado_readonly`) |
| Password | la de `~/.config/ado/ado.env` (`POSTGRES_PASSWORD`) |
| URL JDBC | `jdbc:postgresql://127.0.0.1:5435/ado_final` |

Si necesitas crearla a mano: **Database → New Database Connection → PostgreSQL** y rellena los campos.
Marca **Show all databases** y usa el esquema `public`.

## 3. Recorrer el esquema

1. Despliega `ado_final → public → Tables`.
2. Doble clic en una tabla → pestaña **Data** (registros) y **Properties** (columnas, PK, FK).
3. Pestaña **Constraints** / **Indexes** para ver CHECK, UNIQUE, EXCLUDE e índices.
4. `ado_meta → schema_migrations` muestra qué migraciones están aplicadas.

## 4. Consultas

Abre **SQL Editor** (`Ctrl+]`) y ejecuta, por ejemplo:

```sql
-- Corridas futuras con asientos libres
SELECT o.corrida_id, o.fecha_hora_salida, o.ruta, o.origen, o.destino,
       count(DISTINCT s.asiento_id) FILTER (WHERE d.estado='libre') AS libres
FROM vw_oferta o
JOIN asiento s ON s.corrida_id=o.corrida_id
JOIN disponibilidad d ON d.asiento_id=s.asiento_id
WHERE o.fecha_hora_salida > now()
GROUP BY 1,2,3,4,5 ORDER BY 2 LIMIT 50;
```

Atajos útiles:

| Acción | Atajo |
|---|---|
| Ejecutar sentencia | `Ctrl+Enter` |
| Ejecutar script | `Alt+X` |
| Commit | `Ctrl+Shift+C` (si desactivaste autocommit) |
| Rollback | `Ctrl+Shift+Z` |
| Formatear SQL | `Ctrl+Shift+F` |

## 5. Transacciones desde DBeaver

Por defecto DBeaver usa **autocommit**. Para practicar el flujo transaccional:

1. Desactiva autocommit (icono del rayo en la barra).
2. Ejecuta `BEGIN;` … cambios …
3. `COMMIT` para confirmar o `ROLLBACK` para descartar.
4. Cierra la sesión si quedan transacciones abiertas.

## 6. Diagrama entidad-relación en DBeaver

1. Selecciona el esquema `public`.
2. Clic derecho → **View Diagram** (o `Ctrl+Alt+Shift+D`).
3. Ajusta el layout (*Arrange → Layout*) y activa la leyenda.
4. Exporta: **Export Diagram → PNG / SVG / PDF**.

El proyecto ya incluye diagramas generados desde `pg_catalog`:

- `docs/erd/ado_full.svg|png|pdf`
- `docs/erd/ado_full.mermaid` y `ado_full.dbml`
- `docs/erd/modules/m1…m7.svg`

## 7. Exportar datos

- Tabla → clic derecho → **Export Data** → CSV / JSON / SQL / XLSX.
- Resultado de consulta → botón **Export result set**.

## 8. Comprobaciones rápidas

| Consulta | Resultado esperado |
|---|---|
| `SELECT count(*) FROM pg_class … relkind='r'` en `public` | 30 |
| `SELECT count(*) FROM pg_trigger … NOT tgisinternal` | 0 |
| `SELECT count(*) FROM boleto` | 4,181 (entorno local) |
| `SELECT * FROM vw_ocupacion LIMIT 5` | Ocupación por corrida |

## 9. Problemas frecuentes

| Síntoma | Solución |
|---|---|
| `Connection refused` | `./scripts/start-database.sh` |
| `password authentication failed` | Revisa `POSTGRES_PASSWORD` en `~/.config/ado/ado.env` |
| No aparecen tablas | Verifica esquema `public` y *Show all databases* |
| Error de driver | Descarga el driver PostgreSQL en el asistente (DBeaver lo sugiere) |
| Consulta bloqueada | Revisa `pg_stat_activity`; cierra transacciones abiertas de otra pestaña |
