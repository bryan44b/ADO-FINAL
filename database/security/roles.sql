-- =====================================================================
-- ADO-FINAL · Arquitectura de privilegios mínimos (PostgreSQL 18)
-- Ejecutar como superusuario (ado_admin). Idempotente.
--
-- Roles de grupo (NOLOGIN) + un único rol de lectura con LOGIN.
-- Los roles operativos se asignan a las cuentas que use el backend.
-- =====================================================================
BEGIN;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ado_owner') THEN
    CREATE ROLE ado_owner NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ado_migrator') THEN
    CREATE ROLE ado_migrator NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ado_backend') THEN
    CREATE ROLE ado_backend NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ado_auditor') THEN
    CREATE ROLE ado_auditor NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ado_backup') THEN
    CREATE ROLE ado_backup NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ado_readonly') THEN
    CREATE ROLE ado_readonly LOGIN PASSWORD 'CAMBIAR_EN_SETUP';
  END IF;
END $$;

-- Propiedad lógica del esquema.
ALTER SCHEMA public OWNER TO ado_owner;
GRANT USAGE ON SCHEMA public TO ado_backend, ado_readonly, ado_auditor, ado_migrator;
GRANT USAGE ON SCHEMA ado_meta TO ado_auditor, ado_readonly;

-- Migrador: DDL sobre el esquema.
GRANT CREATE ON SCHEMA public TO ado_migrator;

-- Backend: DML sobre las tablas de negocio, sin DDL.
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO ado_backend;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO ado_backend;
ALTER DEFAULT PRIVILEGES FOR ROLE ado_owner IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO ado_backend;
ALTER DEFAULT PRIVILEGES FOR ROLE ado_owner IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO ado_backend;

-- Lectura: solo SELECT.
GRANT SELECT ON ALL TABLES IN SCHEMA public TO ado_readonly;
ALTER DEFAULT PRIVILEGES FOR ROLE ado_owner IN SCHEMA public
  GRANT SELECT ON TABLES TO ado_readonly;

-- Auditoría: lectura de vistas y del registro de migraciones.
GRANT SELECT ON ado_meta.schema_migrations TO ado_auditor;

-- El backend no puede alterar datos fiscales ya emitidos ni cancelaciones cerradas
-- mediante la revocación de UPDATE en columnas críticas (defensa en profundidad).
REVOKE UPDATE (uuid_sat, folio_factura, total) ON factura FROM ado_backend;
REVOKE DELETE ON factura, boleto, pago, cancelacion, detalle_saldo_max FROM ado_backend;
REVOKE TRUNCATE ON ALL TABLES IN SCHEMA public FROM ado_backend;

COMMIT;
