# Registro de riesgos — ADO-FINAL

Probabilidad e impacto en escala Baja / Media / Alta. El riesgo residual asume los controles actuales.

| ID | Riesgo | Prob. | Impacto | Control actual | Riesgo residual | Mitigación propuesta |
|---|---|---|---|---|---|---|
| RISK-01 | Exposición de PostgreSQL a la red | Baja | Alto | Bind a `127.0.0.1` | Bajo | Firewall + `pg_hba` por subred |
| RISK-02 | Sobreventa por concurrencia | Baja | Alto | `FOR UPDATE` + prueba TC-023 | Bajo | Monitoreo de conflictos 409 |
| RISK-03 | Doble pago o doble reembolso | Baja | Alto | Índices únicos parciales + pruebas | Bajo | Alertas sobre intentos duplicados |
| RISK-04 | Manipulación de precios desde el cliente | Baja | Alto | Precio calculado en servidor | Bajo | Firma/auditoría de tarifas |
| RISK-05 | Suplantación de cliente | Alta | Alto | Sin autenticación | **Alto** | Argon2id + JWT + autorización por recurso |
| RISK-06 | Fuga de datos personales | Media | Alto | Roles, endpoints acotados | Medio | Enmascarado y RLS |
| RISK-07 | Respaldo sin cifrar | Media | Alto | `.gitignore`, permisos del directorio | Medio | Cifrado `age`/`gpg` |
| RISK-08 | Factura simulada usada como CFDI | Media | Alto | `timbrado:false` + advertencia | Medio | Integración con PAC |
| RISK-09 | Pérdida de datos por `DROP TABLE` de `00_ado_database.sql` | Baja | Alto | Respaldo previo obligatorio | Medio | Renombrar a `00_schema_reset.sql` y pedir confirmación |
| RISK-10 | Bloqueos por consultas de reporte | Media | Medio | `statement_timeout` en consola | Bajo | Réplica de lectura |
| RISK-11 | Crecimiento de `disponibilidad` | Media | Medio | Índices y ANALYZE | Medio | Particionamiento por fecha |
| RISK-12 | Secuencias desincronizadas | Baja | Medio | `setval` documentado | Bajo | Verificación en `healthcheck.sh` |
| RISK-13 | Dependencia de Docker | Baja | Medio | Alternativa nativa documentada | Bajo | Script de instalación nativa |
| RISK-14 | Zona horaria ambigua (`TIMESTAMP`) | Media | Medio | Todo en `America/Mexico_City` | Medio | Migrar a `TIMESTAMPTZ` |
| RISK-15 | Pruebas que cierran conexiones de `ado_final` | Media | Bajo | Solo en local, documentado | Bajo | Base de pruebas persistente |

## Prioridad

1. RISK-05 (autenticación) — **Alto**.
2. RISK-07 (cifrado de respaldos) — Medio-Alto.
3. RISK-08 (facturación) y RISK-14 (zonas horarias) — Medio.
4. Resto — Bajo/Medio con controles existentes.
