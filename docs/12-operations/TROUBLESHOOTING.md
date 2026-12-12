# Solución de problemas — ADO-FINAL

## Base de datos

| Síntoma | Diagnóstico | Solución |
|---|---|---|
| `port is already allocated` | Otro contenedor usa 5435 | Cambia `ADO_DB_PORT` en `~/.config/ado/ado.env` y `docker compose up -d` |
| `password authentication failed` | Contraseña distinta a la del volumen | Usa la de `~/.config/ado/ado.env`; si el volumen es viejo, decide si recrear |
| `database "ado_final" does not exist` | Volumen inicializado antes de cambiar el nombre | `./scripts/create_database.sh` o recrear |
| `role "ado_admin" does not exist` | Volumen de otra instalación | `docker compose down -v` **solo** con respaldo |
| `extension "btree_gist" is not available` | Imagen no oficial | Usa `postgres:18` del repositorio oficial |
| Contenedor reinicia en bucle | Contraseña vacía o `POSTGRES_PASSWORD` no definida | Revisa `--env-file` |

## Carga de datos

| Síntoma | Causa | Solución |
|---|---|---|
| Falla en `factura.sql` por `23503` | `cuenta` no cargada | Respeta el orden de `cargar_ado.sql` |
| Falla en `carrito_reservacion.sql` | Se cargó antes que facturación | Usa `scripts/load_database.sh` |
| `syntax error at or near "\set"` | Se usó PowerShell-syntax en Bash | Pasa `-v run_verificacion=1` |
| Carga muy lenta | `asiento`/`disponibilidad` masivos | Es esperado (~2 min); no interrumpas |
| `duplicate key` tras recarga parcial | Secuencia desincronizada | `setval` (ver `SEQUENCE_MANAGEMENT.md`) |

## API

| Síntoma | Causa | Solución |
|---|---|---|
| `/api/health` → 503 | Base caída o credenciales | `./scripts/status-database.sh` |
| `401 NO_AUTORIZADO` | `ADO_API_KEY` definida | Envía `X-API-Key` |
| `400 VALIDACION` | Parámetros incorrectos | Revisa `error.details` |
| `409 ASIENTO_OCUPADO` | Otro proceso lo bloqueó | Elige otro asiento o espera la expiración |
| `409 RESERVACION_EXPIRADA` | Pasaron más de 15 min | Crea una reservación nueva |
| `422 MONTO_NO_COINCIDE` | Enviaste `monto` distinto | Omite `monto` o usa el total |
| `500 INTERNO` | Error no controlado | Busca el `request_id` en el log de la API |
| App en blanco | Build del frontend ausente | `cd frontend && npm run build` |
| `/erd.json` 404 | No se generó el ERD | `node database/scripts/generate_erd.mjs` |

## DBeaver

| Síntoma | Solución |
|---|---|
| No conecta | Verifica puerto 5435 y que el contenedor esté `healthy` |
| No lista tablas | Esquema `public`; activa *Show all databases* |
| Error de driver | Descarga el driver PostgreSQL en el asistente |
| Consulta bloqueada | Cierra transacciones abiertas de otras pestañas |

## Pruebas

| Síntoma | Causa | Solución |
|---|---|---|
| `TEMPLATE database is being accessed` | Conexiones activas a `ado_final` | El script las cierra; si persiste, detén la API |
| API de prueba no arranca | Puerto 8091 ocupado | `fuser -k 8091/tcp` |
| `TC-018` devuelve 500 | Servidor con código antiguo | Reinicia la API |
| Faltan asientos libres | Datos de prueba agotados | Recarga la base o usa otra corrida |

## Recuperación de desastres

1. No escribas más datos sobre la base afectada.
2. Detén la API: `pkill -f "tsx src/server.ts"`.
3. Restaura el último respaldo en una base nueva y valida:
   ```bash
   ./scripts/restore-database.sh backups/<archivo>.dump ado_final_restore
   ```
4. Compara conteos (`boleto`, `pago`, `asiento`) con el respaldo.
5. Solo entonces sustituye la base de trabajo.
