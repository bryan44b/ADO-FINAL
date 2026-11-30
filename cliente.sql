-- =====================================================
-- BD ADO: tabla cliente con 2000 registros de ejemplo
-- PostgreSQL
-- =====================================================

DROP TABLE IF EXISTS cliente CASCADE;

CREATE TABLE cliente (
    cliente_id       CHAR(12)     PRIMARY KEY,
    nombres          VARCHAR(80)  NOT NULL,
    apellidos        VARCHAR(100) NOT NULL,
    correo           VARCHAR(100) UNIQUE NOT NULL,
    telefono         CHAR(10),
    CONSTRAINT ck_cliente_id CHECK (cliente_id ~ '^[0-9]{12}$'),
    CONSTRAINT ck_cliente_tel CHECK (telefono ~ '^[0-9]{10}$')
);

-- Generación de 2000 clientes
-- cliente_id: 12 dígitos = prefijo variable de 6 dígitos (lista pref) + 6 dígitos (conserva el 0 inicial)
WITH cat AS (
    SELECT
        ARRAY['María','José','Ana','Carlos','Laura','Miguel','Daniela','Luis','Paola','Ricardo',
              'Fernanda','Jorge','Sofía','Alejandro','Valeria','Diego','Gabriela','Roberto','Karla','Eduardo',
              'Mariana','Fernando','Andrea','Javier','Patricia','Raúl','Verónica','Héctor','Lucía','Óscar',
              'María Fernanda','José Luis','Ana Sofía','Carlos Alberto','Laura Patricia','Miguel Ángel',
              'Daniela Guadalupe','Luis Enrique','Paola Alejandra','Ricardo Javier','Juan Carlos','Rosa María',
              'Francisco Javier','Claudia Ivonne','Pedro','Elena','Sergio','Isabel','Arturo','Adriana'] AS nom,
        ARRAY['López','Martínez','Hernández','García','González','Pérez','Rodríguez','Sánchez','Ramírez','Cruz',
              'Flores','Gómez','Morales','Vázquez','Jiménez','Reyes','Díaz','Torres','Gutiérrez','Ruiz',
              'Mendoza','Aguilar','Ortiz','Castillo','Vargas','Romero','Álvarez','Méndez','Silva','Rojas',
              'Medina','Herrera','Castro','Guerrero','Ríos','Salazar','Ramos','Domínguez','Navarro','Cortés'] AS ape,
        -- Ladas de ciudades del mapa de rutas ADO (ver apunte de estados al final)
        ARRAY['55','921','922','229','228','271','272','782','783','833','899','868',
              '771','777','222','951','954','958','971','961','962','967','916','993',
              '938','981','999','998','984','987','983','762','744','755','753'] AS lada,
        -- Dominios de correo reales
        ARRAY['gmail.com','hotmail.com','outlook.com','yahoo.com.mx','live.com.mx','yahoo.com','live.com'] AS dom,
        -- Prefijos (inicio) de los folios de cliente
        ARRAY['020170','050157','090171','010163','030158','040172','060149','070165',
              '080154','100168','110152','120160','140175','150146','160169','170155'] AS pref
),
base AS (
    SELECT
        n,
        cat.nom [1 + floor(random() * array_length(cat.nom, 1))::int]  AS nombre,
        cat.ape [1 + floor(random() * array_length(cat.ape, 1))::int]  AS ap_pat,
        cat.ape [1 + floor(random() * array_length(cat.ape, 1))::int]  AS ap_mat,
        cat.lada[1 + floor(random() * array_length(cat.lada, 1))::int] AS lada,
        cat.dom [1 + floor(random() * array_length(cat.dom, 1))::int]  AS dominio,
        cat.pref[1 + floor(random() * array_length(cat.pref, 1))::int] AS prefijo
    FROM generate_series(1, 2000) AS n
    CROSS JOIN cat
)
INSERT INTO cliente (cliente_id, nombres, apellidos, correo, telefono)
SELECT
    -- prefijo variable + 6 dígitos; el sufijo es función inyectiva de n (7919 es coprimo con 10^6),
    -- así que los 2000 folios son únicos sin importar el prefijo que toque
    prefijo || lpad(((n * 7919 + 113000) % 1000000)::text, 6, '0'),
    nombre,
    ap_pat || ' ' || ap_mat,
    -- correo sin acentos ni espacios; el consecutivo garantiza que sea único
    translate(lower(split_part(nombre, ' ', 1)), 'áéíóúñü', 'aeiounu')
        || '.' || translate(lower(ap_pat), 'áéíóúñü', 'aeiounu')
        || n || '@' || dominio,
    -- lada + resto aleatorio, siempre 10 dígitos (la lada 55 usa 2 dígitos, las demás 3)
    lada || lpad(floor(random() * power(10, 10 - length(lada)))::bigint::text, 10 - length(lada), '0')
FROM base;

-- Verificación
SELECT COUNT(*) AS total_clientes FROM cliente;
SELECT * FROM cliente ORDER BY cliente_id LIMIT 10;
