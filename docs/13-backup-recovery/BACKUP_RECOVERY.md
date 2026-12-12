# Respaldo y recuperación — ADO-FINAL

## 1. Estrategia implementada

| Elemento | Implementación |
|---|---|
| Herramienta | `pg_dump --format=custom --compress=9` |
| Comando | `./scripts/backup-database.sh` |
| Destino | `backups/ado_final_YYYYmmdd_HHMMSS.dump` (fuera de Git) |
| Verificación | `pg_restore --list` debe ser legible |
| Retención | `RETENCION_DIAS` (por defecto 14) |
| Restauración | `./scripts/restore-database.sh <dump> [base_destino]` |

## 2. Resultados medidos (2026-12-11)

| Prueba | Resultado |
|---|---|
| Respaldo | 36 MB, comprimido, `pg_restore --list` OK |
| Restauración en `ado_final_restore` | 30 tablas, 4,181 boletos, 3,618,441 asientos |
| Integridad del archivo | Legible y restaurable sin errores |
| Persistencia tras reinicio | Conteos idénticos antes/después |

Evidencias: `evidencia/local/persistencia.txt`, `evidencia/local/restore.txt`.

## 3. Procedimiento de respaldo

```bash
# Manual
./scripts/backup-database.sh

# Programado (ejemplo con cron, 02:30 diario)
30 2 * * * cd /home/tramas/Projects/ADO-FINAL && ./scripts/backup-database.sh >> backups/cron.log 2>&1
```

Buenas prácticas:

- Copiar los `.dump` a otro disco o almacenamiento externo.
- Cifrar si contienen datos personales: `age -r <clave> -o file.dump.age file.dump`.
- Probar la restauración al menos una vez al mes.

## 4. Restauración paso a paso

```bash
# 1. Elegir respaldo
ls -lh backups/

# 2. Restaurar en base independiente (nunca sobre producción)
./scripts/restore-database.sh backups/ado_final_20261211_044208.dump ado_final_restore

# 3. Validar
psql -d ado_final_restore -c "SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind='r';"
psql -d ado_final_restore -c "SELECT count(*) FROM boleto;"
psql -d ado_final_restore -f 99_verificacion.sql
```

El script **rechaza** restaurar sobre `ado_final` para evitar sobrescribir producción.

## 5. Objetivos de recuperación

| Objetivo | Propuesto | Medido |
|---|---|---|
| **RPO** (pérdida máxima aceptable) | 24 h con respaldo diario; 1 h si se añade WAL archiving | No medido (sin WAL archiving) |
| **RTO** (tiempo de restauración) | < 15 min | **~2 min** para 859 MB en local |
| Retención | 14 días | Configurable |
| Prueba de restauración | Mensual | Ejecutada 1 vez (2026-12-11) |

> RPO/RTO son **propuestas**; solo el RTO está medido en este entorno.

## 6. Recuperación ante escenarios

| Escenario | Procedimiento |
|---|---|
| Borrado accidental de filas | Restaurar el dump en una base nueva, extraer las filas y reinsertarlas |
| Migración fallida | Las migraciones son aditivas y transaccionales; si fallan, `ROLLBACK` y corrige el script |
| Corrupción del volumen | `docker compose down`, restaurar el dump en un volumen nuevo |
| Reinicio inesperado | El contenedor reinicia solo (`restart: unless-stopped`); PostgreSQL hace crash recovery |
| Interrupción durante una transacción | PostgreSQL deshace la transacción incompleta al recuperar |

## 7. Respaldo del volumen (complementario)

```bash
docker run --rm -v ado_pgdata:/data -v "$PWD/backups":/backup alpine \
  tar czf /backup/volumen_$(date +%F).tgz -C /data .
```

Útil para recuperar el clúster completo, pero **no** sustituye al dump lógico
(que es portable entre versiones y permite restauración selectiva).

## 8. Limitaciones

- No hay WAL archiving ni PITR (point-in-time recovery).
- No hay réplica.
- Los respaldos no están cifrados por defecto.
- La retención se aplica solo a `backups/*.dump`, no a copias externas.
