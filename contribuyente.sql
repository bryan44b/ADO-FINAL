-- =====================================================================
-- BD ADO | Datos de ejemplo: CONTRIBUYENTE (50 registros)
-- Valores escritos directamente (sin random, arrays ni funciones).
-- Requiere cuenta.sql (cuentas 1 a 1400).
-- 45 personas físicas: los titulares de las cuentas 1 a 45, con RFC formado
--   con su nombre y fecha de nacimiento, y su código postal de la cuenta.
--   (su correo coincide 1:1 con cliente.correo).
-- 5 personas morales (46..50, LENGTH(rfc) = 12): empresas registradas por las cuentas 2, 9, 20, 33 y 41
--   (esas cuentas tienen dos contribuyentes; conservan su correo corporativo de facturación).
-- Régimen fiscal y uso de CFDI según catálogos del SAT:
--   601 General personas morales (G03)   603 Personas morales sin fines de lucro (G03)
--   605 Sueldos y salarios (S01)          606 Arrendamiento (G03)
--   612 Actividad empresarial (G03)       616 Sin obligaciones fiscales (S01)
--   626 RESICO (G03)
-- Datos ficticios.
-- Para repetir la carga:  TRUNCATE contribuyente RESTART IDENTITY CASCADE;
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

INSERT INTO contribuyente (contribuyente_id, cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo) VALUES
    (1, 1, 'RESE590224K21', 'ELENA REYES SILVA', '605', 'S01', '87245', 'elena.reyes.silva@correo.com'),
    (2, 2, 'GURE530605B7A', 'EDUARDO GUERRERO RUIZ', '612', 'G03', '87824', 'eduardo.guerrero.ruiz@correo.com'),
    (3, 3, 'RURD750312H45', 'DANIELA GUADALUPE RUIZ RODRIGUEZ', '626', 'G03', '68811', 'daniela.ruiz.rodriguez@correo.com'),
    (4, 4, 'RUGD010730QJ8', 'DANIELA GUADALUPE RUIZ GUERRERO', '605', 'S01', '03391', 'daniela.ruiz.guerrero@correo.com'),
    (5, 5, 'SADF740902M93', 'FERNANDO SALAZAR DIAZ', '612', 'G03', '42517', 'fernando.salazar.diaz@correo.com'),
    (6, 6, 'HEMP760214TX6', 'PAOLA ALEJANDRA HERNANDEZ MENDOZA', '626', 'G03', '29650', 'paola.hernandez.mendoza@correo.com'),
    (7, 7, 'TOAA8507083R1', 'ALEJANDRO TORRES AGUILAR', '605', 'S01', '86687', 'alejandro.torres.aguilar@correo.com'),
    (8, 8, 'COMR550702LG4', 'RICARDO JAVIER CORTES MARTINEZ', '606', 'G03', '96927', 'ricardo.cortes.martinez@correo.com'),
    (9, 9, 'ROLF810420V52', 'FRANCISCO JAVIER RODRIGUEZ LOPEZ', '612', 'G03', '30508', 'francisco.rodriguez.lopez@correo.com'),
    (10, 10, 'MERL590714DN7', 'LUIS ENRIQUE MENDEZ ROMERO', '616', 'S01', '29550', 'luis.mendez.romero@correo.com'),
    (11, 11, 'HEHK690615A39', 'KARLA HERNANDEZ HERRERA', '605', 'S01', '30984', 'karla.hernandez.herrera@correo.com'),
    (12, 12, 'NARL751107PW2', 'LAURA PATRICIA NAVARRO RODRIGUEZ', '626', 'G03', '03146', 'laura.navarro.rodriguez@correo.com'),
    (13, 13, 'CURF760713J84', 'FERNANDO CRUZ RIOS', '612', 'G03', '89760', 'fernando.cruz.rios@correo.com'),
    (14, 14, 'MENA851011ZE5', 'ARTURO MENDEZ NAVARRO', '605', 'S01', '86829', 'arturo.mendez.navarro@correo.com'),
    (15, 15, 'LOSA740614C64', 'ANA LOPEZ SANCHEZ', '626', 'G03', '89368', 'ana.lopez.sanchez@correo.com'),
    (16, 16, 'SIPF880426R17', 'MARIA FERNANDA SILVA PEREZ', '605', 'S01', '42427', 'maria.silva.perez@correo.com'),
    (17, 17, 'ROAF601001NB9', 'FERNANDO ROJAS ALVAREZ', '606', 'G03', '01593', 'fernando.rojas.alvarez@correo.com'),
    (18, 18, 'LOCJ670212F25', 'JUAN CARLOS LOPEZ CRUZ', '612', 'G03', '89593', 'juan.lopez.cruz@correo.com'),
    (19, 19, 'RISR731104W48', 'RICARDO RIOS SANCHEZ', '605', 'S01', '71578', 'ricardo.rios.sanchez@correo.com'),
    (20, 20, 'CORL521003T5A', 'JOSE LUIS CORTES RIOS', '616', 'S01', '72223', 'jose.cortes.rios@correo.com'),
    (21, 21, 'HEGC890322UM1', 'CLAUDIA IVONNE HERNANDEZ GUTIERREZ', '626', 'G03', '40302', 'claudia.hernandez.gutierrez@correo.com'),
    (22, 22, 'ROGF540305Q63', 'MARIA FERNANDA ROMERO GONZALEZ', '605', 'S01', '01793', 'maria.romero.gonzalez@correo.com'),
    (23, 23, 'HELH830909BK2', 'HECTOR HERRERA LOPEZ', '612', 'G03', '71495', 'hector.herrera.lopez@correo.com'),
    (24, 24, 'AUSL870211E78', 'LUIS ENRIQUE AGUILAR SALAZAR', '626', 'G03', '39250', 'luis.aguilar.salazar@correo.com'),
    (25, 25, 'GOAE660210HS5', 'ELENA GONZALEZ ALVAREZ', '605', 'S01', '89060', 'elena.gonzalez.alvarez@correo.com'),
    (26, 26, 'LODD790506P91', 'DIEGO LOPEZ DIAZ', '612', 'G03', '94328', 'diego.lopez.diaz@correo.com'),
    (27, 27, 'MADR920404KC3', 'ROSA MARIA MARTINEZ DIAZ', '605', 'S01', '96441', 'rosa.martinez.diaz@correo.com'),
    (28, 28, 'GAMA571230N26', 'ANA GARCIA MENDEZ', '616', 'S01', '68981', 'ana.garcia.mendez@correo.com'),
    (29, 29, 'SARL661017VJ4', 'LUIS ENRIQUE SALAZAR RUIZ', '606', 'G03', '97386', 'luis.salazar.ruiz@correo.com'),
    (30, 30, 'MAGV630325D87', 'VALERIA MARTINEZ GOMEZ', '626', 'G03', '71751', 'valeria.martinez.gomez@correo.com'),
    (31, 31, 'AURL680304X17', 'LUIS ENRIQUE AGUILAR ROJAS', '605', 'S01', '86184', 'luis.aguilar.rojas@correo.com'),
    (32, 32, 'PETE731209G55', 'ELENA PEREZ TORRES', '612', 'G03', '91399', 'elena.perez.torres@correo.com'),
    (33, 33, 'MAGF630307RA6', 'FRANCISCO JAVIER MARTINEZ GUERRERO', '626', 'G03', '75178', 'francisco.martinez.guerrero@correo.com'),
    (34, 34, 'RIDP020513T29', 'PATRICIA RIOS DIAZ', '605', 'S01', '68270', 'patricia.rios.diaz@correo.com'),
    (35, 35, 'VARC811213LH8', 'CARLOS VARGAS REYES', '612', 'G03', '89579', 'carlos.vargas.reyes@correo.com'),
    (36, 36, 'RECC931213M41', 'CARLOS REYES CORTES', '626', 'G03', '96339', 'carlos.reyes.cortes@correo.com'),
    (37, 37, 'MESF521210Y36', 'FRANCISCO JAVIER MENDEZ SALAZAR', '616', 'S01', '97784', 'francisco.mendez.salazar@correo.com'),
    (38, 38, 'LOML650409C92', 'LUIS ENRIQUE LOPEZ MARTINEZ', '605', 'S01', '01874', 'luis.lopez.martinez@correo.com'),
    (39, 39, 'VAMP930412ZB7', 'PEDRO VAZQUEZ MARTINEZ', '626', 'G03', '97633', 'pedro.vazquez.martinez@correo.com'),
    (40, 40, 'HEGM590204FQ3', 'MIGUEL ANGEL HERNANDEZ GUTIERREZ', '612', 'G03', '62090', 'miguel.hernandez.gutierrez@correo.com'),
    (41, 41, 'ROCJ620603K58', 'JORGE ROMERO CASTRO', '606', 'G03', '94678', 'jorge.romero.castro@correo.com'),
    (42, 42, 'AUPL731128W14', 'JOSE LUIS AGUILAR PEREZ', '605', 'S01', '75877', 'jose.aguilar.perez@correo.com'),
    (43, 43, 'ROSF660522S73', 'FERNANDA ROJAS SALAZAR', '626', 'G03', '03990', 'fernanda.rojas.salazar@correo.com'),
    (44, 44, 'RODA630924J69', 'ANDREA ROMERO DIAZ', '605', 'S01', '39241', 'andrea.romero.diaz@correo.com'),
    (45, 45, 'PEMA620901N38', 'ARTURO PEREZ MENDEZ', '612', 'G03', '24474', 'arturo.perez.mendez@correo.com'),
    (46, 2, 'TCG190314PL5', 'TRANSPORTES Y CARGA DEL GOLFO', '601', 'G03', '96400', 'facturacion@tcgolfo.com'),
    (47, 9, 'SIN110825KQ2', 'SOLUCIONES INDUSTRIALES DEL NORTE', '601', 'G03', '64000', 'contabilidad@sinorte.com'),
    (48, 20, 'FAE150930MX4', 'FUNDACION AYUDA EDUCATIVA', '603', 'G03', '91000', 'administracion@fundayuda.org'),
    (49, 33, 'CMS170221HB8', 'CONSULTORIA Y MANTENIMIENTO DEL SURESTE', '601', 'G03', '86000', 'facturas@cmsureste.com'),
    (50, 41, 'AVT200518GN3', 'AGENCIA DE VIAJES TURISMO MAYA', '601', 'G03', '97000', 'reservaciones@turismomaya.com');

-- Ajusta el contador para que los contribuyentes agregados después sigan en el 51
SELECT setval(pg_get_serial_sequence('contribuyente', 'contribuyente_id'), COALESCE((SELECT MAX(contribuyente_id) FROM contribuyente), 1));

COMMIT;

-- Verificación
SELECT COUNT(*) AS total_contribuyentes FROM contribuyente;                       -- 50
SELECT COUNT(*) AS personas_fisicas FROM contribuyente WHERE LENGTH(rfc) = 13;    -- 45
SELECT COUNT(*) AS personas_morales FROM contribuyente WHERE LENGTH(rfc) = 12;    -- 5
SELECT cuenta_id, COUNT(*) AS contribuyentes
FROM contribuyente GROUP BY cuenta_id HAVING COUNT(*) > 1 ORDER BY cuenta_id;    -- cuentas 2, 9, 20, 33, 41
