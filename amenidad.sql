-- =====================================================================
-- Inserciones generadas para BD ADO | Tabla: amenidad (07 de 30)
-- Filtrado exclusivamente para las 4 marcas:
-- ADO Platino, AU, ADO GL, ADO
-- =====================================================================
SET client_encoding = 'UTF8';
BEGIN;

-- Asientos
INSERT INTO amenidad (nombre) VALUES ('Asientos reclinables 47°') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Asientos reclinables 45°') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Asientos reclinables 30°') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Asientos reclinables 00°') ON CONFLICT (nombre) DO NOTHING;

-- Pantallas y audio
INSERT INTO amenidad (nombre) VALUES ('Pantalla individual') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Pantalla') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Audio individual') ON CONFLICT (nombre) DO NOTHING;

-- Clima, equipaje, sanitarios y conectividad
INSERT INTO amenidad (nombre) VALUES ('Aire acondicionado') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Equipaje') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Sanitario individual') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Sanitario') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Conexión USB/Eléctrica') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Wifi') ON CONFLICT (nombre) DO NOTHING;

-- Alimentos, bebidas, espera y mobiliario
INSERT INTO amenidad (nombre) VALUES ('Comida y agua') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Agua') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Cafetera') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Sala de espera') ON CONFLICT (nombre) DO NOTHING;
INSERT INTO amenidad (nombre) VALUES ('Mesa plegable') ON CONFLICT (nombre) DO NOTHING;

COMMIT;