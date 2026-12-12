# Modelo de amenazas (STRIDE) — ADO-FINAL

| Activo | Superficie | Amenaza (STRIDE) | Vulnerabilidad | Impacto | Prob. | Control existente | Control recomendado | Riesgo residual |
|---|---|---|---|---|---|---|---|---|
| Boletos y pagos | API `POST /api/pagos` | **S**poofing | Sin autenticación de cliente | Suplantar compras | Media | Sin auth (local) | JWT + Argon2id | **Alto** |
| Precios | API reservaciones | **T**ampering | Cliente podría enviar precio | Venta por debajo del costo | Baja | Servidor calcula precio desde `tarifa` | Mantener validación | Bajo |
| Saldo del monedero | `saldo_max`, ledger | **T**ampering | Acceso directo con rol de escritura | Vaciar o inflar saldos | Media | Roles + `CHECK saldo >= 0` + FK/UNIQUE del ledger | Auditoría de movimientos | Medio |
| Boletos históricos | `boleto`, `factura` | **R**epudiation | Operaciones sin bitácora | Negar emisión | Media | `request_id`, logs | `pgaudit` + tabla de auditoría | Medio |
| Datos personales | `cliente`, `cuenta` | **I**nformation disclosure | Rol `ado_admin` con acceso total | Exposición de PII | Media | `ado_readonly` para exploración | RLS/columnas enmascaradas | Medio |
| Consola SQL | `POST /api/sql` | **I**/Elevación | Consultas de escritura | Modificar datos | Baja | Whitelist SELECT+WITH, READ ONLY, timeout | Mismo control + API key | Bajo |
| Disponibilidad | Contenedor PG | **D**enial of service | Consultas costosas | Bloqueo del servicio | Media | `statement_timeout` en consola | `pg_stat_statements` + límites por rol | Medio |
| Esquema | `public` | **E**levation of privilege | Rol con DDL | Alterar restricciones | Baja | `ado_backend` sin `CREATE` | Separar migrador | Bajo |
| Tarifas | `tarifa` | **T**ampering | Inserción de tarifa solapada | Precios inconsistentes | Baja | `EXCLUDE USING gist` | Revisión de cambios | Bajo |
| Asientos | `disponibilidad` | **T**ampering | Sobreventa por concurrencia | Doble venta | Media | `FOR UPDATE` + pruebas | Monitoreo de conflictos | Bajo |
| Credenciales | `~/.config/ado/ado.env` | **I**nformation disclosure | Lectura por otro usuario | Acceso a la base | Baja | Permisos `600` | Gestor de secretos | Bajo |
| Backups | `backups/*.dump` | **I**nformation disclosure | Archivo sin cifrar | Fuga masiva de datos | Media | Fuera de Git (`gitignore`) | Cifrado `age`/`gpg` | Medio |
| Facturación | `POST /api/facturas` | **R**epudiation | UUID simulado | Uso indebido como CFDI | Media | Campos `timbrado:false` y advertencia | Integración PAC | Medio |
| Red | Docker | **S**poofing | Publicar en `0.0.0.0` por error | Exposición a la LAN | Baja | Bind a `127.0.0.1` | Revisión de compose + firewall | Bajo |

## Prioridad de tratamiento

1. **Alta:** autenticación de clientes y autorización por recurso (hoy `TC-018` protege la
   inyección, pero no la identidad).
2. **Alta:** cifrado de respaldos.
3. **Media:** `pgaudit` y alertas de bloqueos.
4. **Media:** TLS si la base deja de ser local.
5. **Baja:** RLS (no hay multi-tenant real).
