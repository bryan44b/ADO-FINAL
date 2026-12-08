-- =====================================================================
-- Inserciones generadas para BD ADO | Tabla: marca_amenidad (08 de 30)
-- Depende de: marca (06) y amenidad (07)
-- =====================================================================
SET client_encoding = 'UTF8';
BEGIN;

-- Marca: ADO Platino
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Platino' AND a.nombre = 'Pantalla touch' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Platino' AND a.nombre = 'Wifi' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Platino' AND a.nombre = 'Reclinables, tipo cama con almohada' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Platino' AND a.nombre = 'Conexión eléctrica' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Platino' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Platino' AND a.nombre = 'Bluetooth' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Platino' AND a.nombre = 'Sanitarios' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Platino' AND a.nombre = 'Bebida de cortesia' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: ADO GL
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO GL' AND a.nombre = 'Pantallas' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO GL' AND a.nombre = 'Mayor espacio' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO GL' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO GL' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO GL' AND a.nombre = 'Sanitarios' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO GL' AND a.nombre = 'Bebida de cortesia' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO GL' AND a.nombre = 'Wifi' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: ADO
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO' AND a.nombre = 'Reclinables' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO' AND a.nombre = 'Pantallas HD' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO' AND a.nombre = 'Portaequipaje' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO' AND a.nombre = 'Wifi' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO' AND a.nombre = 'Sanitario' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: Diamante
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Reclinables, tipo cama con almohada' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Hileras de asientos: dobles e individuales' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Mayor espacio' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Pantallas touch' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Pantallas HD' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Wifi' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Conexiones electricas' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Bebida de cortesia' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Portaequipaje' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Audio individual' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Diamante' AND a.nombre = 'Sanitarios' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: Estrella de Oro Pluss
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro Pluss' AND a.nombre = 'Reclinables' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro Pluss' AND a.nombre = 'Mayor espacio' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro Pluss' AND a.nombre = 'Bebida de cortesia' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro Pluss' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro Pluss' AND a.nombre = 'Conexiones electricas' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro Pluss' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro Pluss' AND a.nombre = 'Portaequipaje' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro Pluss' AND a.nombre = 'Sanitarios' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: Estrella de Oro
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro' AND a.nombre = 'Reclinables' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro' AND a.nombre = 'Pantallas HD' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro' AND a.nombre = 'Portaequipaje' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Estrella de Oro' AND a.nombre = 'Sanitario' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: Texcoco Plus
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Texcoco Plus' AND a.nombre = 'Reclinables' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Texcoco Plus' AND a.nombre = 'Pantallas HD' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Texcoco Plus' AND a.nombre = 'Conexiones electricas' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Texcoco Plus' AND a.nombre = 'Sanitario' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Texcoco Plus' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: AU
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'AU' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'AU' AND a.nombre = 'Conexiones electricas' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'AU' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'AU' AND a.nombre = 'Portaequipaje' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: Cristobal Colon
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Cristobal Colon' AND a.nombre = 'Reclinables' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Cristobal Colon' AND a.nombre = 'Pantallas HD' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Cristobal Colon' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Cristobal Colon' AND a.nombre = 'Portaequipaje' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Cristobal Colon' AND a.nombre = 'Sanitario' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: Cuenca
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Cuenca' AND a.nombre = 'Pantallas HD' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'Cuenca' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: ADO Aeropuerto
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Aeropuerto' AND a.nombre = 'Pantallas' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Aeropuerto' AND a.nombre = 'Mayor espacio' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Aeropuerto' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Aeropuerto' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Aeropuerto' AND a.nombre = 'Sanitarios' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Aeropuerto' AND a.nombre = 'Wifi' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: ADO Conecta
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Conecta' AND a.nombre = 'Reclinables' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Conecta' AND a.nombre = 'A/A' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Conecta' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'ADO Conecta' AND a.nombre = 'Portaequipaje' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

-- Marca: OCC
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'OCC' AND a.nombre = 'USB' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'OCC' AND a.nombre = 'Reclinables' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;
INSERT INTO marca_amenidad (marca_id, amenidad_id)
SELECT m.marca_id, a.amenidad_id FROM marca m CROSS JOIN amenidad a
WHERE m.nombre = 'OCC' AND a.nombre = 'Entretenimiento a bordo' ON CONFLICT (marca_id, amenidad_id) DO NOTHING;

COMMIT;