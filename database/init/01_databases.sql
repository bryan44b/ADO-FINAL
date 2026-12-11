-- Se ejecuta una sola vez, al inicializar el volumen de datos.
-- Crea la base de pruebas y prepara extensiones.
CREATE DATABASE ado_final_test OWNER ado_admin;

\connect ado_final
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

\connect ado_final_test
CREATE EXTENSION IF NOT EXISTS btree_gist;
