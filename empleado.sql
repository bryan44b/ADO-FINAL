-- BD ADO | Datos de prueba de empleado (100 registros).
-- Las claves 1 a 13 corresponden a la base del equipo.
-- Requiere las terminales 1 a 6 en el esquema ado.
SET client_encoding = 'UTF8';

BEGIN;
LOCK TABLE ado.empleado IN SHARE ROW EXCLUSIVE MODE;

INSERT INTO ado.empleado
    (empleado_id, nombre, apellido_paterno, apellido_materno, tipo_empleado, terminal_id)
VALUES
    (1, 'Juan', 'Pérez', 'López', 'conductor', 1),
    (2, 'Pedro', 'Ramírez', 'Soto', 'conductor', 1),
    (3, 'José', 'Hernández', 'Díaz', 'conductor', 2),
    (4, 'María', 'García', 'Ruiz', 'taquillero', 1),
    (5, 'Laura', 'Martínez', 'Cruz', 'taquillero', 3),
    (6, 'Ricardo', 'Torres', 'Mendoza', 'conductor', 1),
    (7, 'Fernando', 'Gómez', 'Rivas', 'conductor', 1),
    (8, 'Alejandro', 'Castillo', 'Peña', 'conductor', 2),
    (9, 'Héctor', 'Vargas', 'Luna', 'conductor', 3),
    (10, 'Sofía', 'Navarro', 'Ortiz', 'taquillero', 2),
    (11, 'Daniela', 'Flores', 'Ramos', 'taquillero', 5),
    (12, 'Gabriela', 'Morales', 'Cano', 'supervisor', 1),
    (13, 'Jorge', 'Silva', 'Bravo', 'administrativo', 1),
    (14, 'Mónica', 'Díaz', 'Estrada', 'conductor', 1),
    (15, 'Karla', 'López', 'Herrera', 'conductor', 2),
    (16, 'César', 'Castillo', 'García', 'conductor', 3),
    (17, 'Mónica', 'Castillo', 'Bautista', 'taquillero', 4),
    (18, 'Alejandra', 'Flores', 'Cruz', 'taquillero', 5),
    (19, 'Camila', 'Estrada', 'López', 'supervisor', 6),
    (20, 'César', 'Díaz', 'Herrera', 'administrativo', 1),
    (21, 'Santiago', 'Herrera', 'Cruz', 'conductor', 2),
    (22, 'Arturo', 'Jiménez', 'Cruz', 'conductor', 3),
    (23, 'Alejandra', 'Cruz', 'Bautista', 'conductor', 4),
    (24, 'Irene', 'González', 'López', 'taquillero', 5),
    (25, 'Óscar', 'Herrera', 'Pérez', 'taquillero', 6),
    (26, 'Alejandra', 'Torres', 'Jiménez', 'supervisor', 1),
    (27, 'Óscar', 'Flores', 'Bautista', 'administrativo', 2),
    (28, 'Arturo', 'Estrada', 'Bautista', 'conductor', 3),
    (29, 'Arturo', 'Jiménez', 'Hernández', 'conductor', 4),
    (30, 'Karla', 'Díaz', 'Cruz', 'conductor', 5),
    (31, 'Diego', 'Reyes', 'Hernández', 'taquillero', 6),
    (32, 'Eduardo', 'Jiménez', 'Castillo', 'taquillero', 1),
    (33, 'Óscar', 'Cruz', 'Flores', 'supervisor', 2),
    (34, 'Mariana', 'López', 'Castillo', 'administrativo', 3),
    (35, 'Arturo', 'Castillo', 'Hernández', 'conductor', 4),
    (36, 'Mariana', 'Hernández', 'Castillo', 'conductor', 5),
    (37, 'Óscar', 'Herrera', 'Salazar', 'conductor', 6),
    (38, 'Irene', 'Torres', 'Cruz', 'taquillero', 1),
    (39, 'Ana', 'García', 'Jiménez', 'taquillero', 2),
    (40, 'Arturo', 'Hernández', 'Salazar', 'supervisor', 3),
    (41, 'César', 'Pérez', 'García', 'administrativo', 4),
    (42, 'Valeria', 'Pérez', 'Reyes', 'conductor', 5),
    (43, 'Santiago', 'Flores', 'Pérez', 'conductor', 6),
    (44, 'Lucía', 'Hernández', 'López', 'conductor', 1),
    (45, 'Diego', 'Bautista', 'Hernández', 'taquillero', 2),
    (46, 'Diego', 'García', 'González', 'taquillero', 3),
    (47, 'Diego', 'Hernández', 'Díaz', 'supervisor', 4),
    (48, 'Óscar', 'González', 'Jiménez', 'administrativo', 5),
    (49, 'Óscar', 'García', 'Aguilar', 'conductor', 6),
    (50, 'Alejandra', 'Estrada', 'González', 'conductor', 1),
    (51, 'Arturo', 'Reyes', 'Pérez', 'conductor', 2),
    (52, 'Diego', 'García', 'Castillo', 'taquillero', 3),
    (53, 'César', 'Hernández', 'Herrera', 'taquillero', 4),
    (54, 'Jesús', 'Díaz', 'Torres', 'supervisor', 5),
    (55, 'Mariana', 'Castillo', 'Ramírez', 'administrativo', 6),
    (56, 'Camila', 'Torres', 'Díaz', 'conductor', 1),
    (57, 'Alejandra', 'Hernández', 'Cruz', 'conductor', 2),
    (58, 'Iván', 'Salazar', 'Díaz', 'conductor', 3),
    (59, 'Eduardo', 'Hernández', 'Bautista', 'taquillero', 4),
    (60, 'Santiago', 'Torres', 'Salazar', 'taquillero', 5),
    (61, 'Alejandra', 'López', 'Salazar', 'supervisor', 6),
    (62, 'Irene', 'Torres', 'Díaz', 'administrativo', 1),
    (63, 'Diego', 'Reyes', 'Jiménez', 'conductor', 2),
    (64, 'Alejandra', 'Jiménez', 'González', 'conductor', 3),
    (65, 'Alejandra', 'Reyes', 'Ramírez', 'conductor', 4),
    (66, 'Mariana', 'Pérez', 'Flores', 'taquillero', 5),
    (67, 'César', 'Cruz', 'Bautista', 'taquillero', 6),
    (68, 'Mónica', 'Torres', 'Hernández', 'supervisor', 1),
    (69, 'Lucía', 'Salazar', 'Estrada', 'administrativo', 2),
    (70, 'Camila', 'Flores', 'Aguilar', 'conductor', 3),
    (71, 'Mariana', 'Salazar', 'Herrera', 'conductor', 4),
    (72, 'César', 'Aguilar', 'López', 'conductor', 5),
    (73, 'Santiago', 'Salazar', 'Herrera', 'taquillero', 6),
    (74, 'Camila', 'García', 'Castillo', 'taquillero', 1),
    (75, 'Irene', 'Jiménez', 'Pérez', 'supervisor', 2),
    (76, 'Ana', 'Bautista', 'Aguilar', 'administrativo', 3),
    (77, 'Karla', 'Jiménez', 'Cruz', 'conductor', 4),
    (78, 'Irene', 'González', 'Salazar', 'conductor', 5),
    (79, 'Ana', 'Torres', 'Salazar', 'conductor', 6),
    (80, 'Iván', 'Flores', 'Cruz', 'taquillero', 1),
    (81, 'Lucía', 'García', 'Hernández', 'taquillero', 2),
    (82, 'Iván', 'González', 'Hernández', 'supervisor', 3),
    (83, 'Ana', 'Aguilar', 'Flores', 'administrativo', 4),
    (84, 'Camila', 'Jiménez', 'Reyes', 'conductor', 5),
    (85, 'Diego', 'Díaz', 'Flores', 'conductor', 6),
    (86, 'Iván', 'Hernández', 'Castillo', 'conductor', 1),
    (87, 'Luis', 'Flores', 'Castillo', 'taquillero', 2),
    (88, 'Camila', 'Jiménez', 'Torres', 'taquillero', 3),
    (89, 'Jesús', 'Ramírez', 'Aguilar', 'supervisor', 4),
    (90, 'Karla', 'Bautista', 'González', 'administrativo', 5),
    (91, 'Ana', 'Jiménez', 'Cruz', 'conductor', 6),
    (92, 'Iván', 'Díaz', 'Bautista', 'conductor', 1),
    (93, 'Mariana', 'Cruz', 'Reyes', 'conductor', 2),
    (94, 'Ana', 'García', 'Díaz', 'taquillero', 3),
    (95, 'Mónica', 'Aguilar', 'Herrera', 'taquillero', 4),
    (96, 'Arturo', 'Salazar', 'Castillo', 'supervisor', 5),
    (97, 'Mónica', 'Cruz', 'García', 'administrativo', 6),
    (98, 'Diego', 'López', 'Flores', 'conductor', 1),
    (99, 'Karla', 'Bautista', 'Hernández', 'conductor', 2),
    (100, 'Óscar', 'Pérez', 'López', 'conductor', 3)
ON CONFLICT (empleado_id) DO NOTHING;

-- Sincronizar el contador de la clave primaria con los registros cargados.
SELECT setval(pg_get_serial_sequence('ado.empleado', 'empleado_id'),
              (SELECT MAX(empleado_id) FROM ado.empleado));

COMMIT;

-- Comprobar los 100 empleados del lote.
SELECT tipo_empleado, COUNT(*) AS cantidad
FROM ado.empleado
WHERE empleado_id BETWEEN 1 AND 100
GROUP BY tipo_empleado
ORDER BY tipo_empleado;
