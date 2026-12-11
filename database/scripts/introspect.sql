-- Introspección real del esquema ADO-FINAL desde pg_catalog / information_schema.
-- Salida: un único documento JSON con tablas, columnas, llaves, restricciones e índices.
WITH t AS (
    SELECT c.oid, c.relname
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relkind = 'r'
),
cols AS (
    SELECT t.relname AS tabla,
           a.attnum AS orden,
           a.attname AS columna,
           format_type(a.atttypid, a.atttypmod) AS tipo,
           a.attnotnull AS no_nulo,
           pg_get_expr(d.adbin, d.adrelid) AS por_defecto,
           a.attidentity AS identidad,
           a.attgenerated AS generada,
           col_description(t.oid, a.attnum) AS comentario
    FROM t
    JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum > 0 AND NOT a.attisdropped
    LEFT JOIN pg_attrdef d ON d.adrelid = t.oid AND d.adnum = a.attnum
),
pks AS (
    SELECT t.relname AS tabla, a.attname AS columna
    FROM t JOIN pg_constraint con ON con.conrelid = t.oid AND con.contype = 'p'
    JOIN unnest(con.conkey) k ON true
    JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum = k
),
fks AS (
    SELECT t.relname AS tabla,
           con.conname AS nombre,
           a.attname AS columna,
           rt.relname AS tabla_ref,
           ra.attname AS columna_ref,
           con.confdeltype AS on_delete
    FROM t
    JOIN pg_constraint con ON con.conrelid = t.oid AND con.contype = 'f'
    JOIN t rt ON rt.oid = con.confrelid
    JOIN unnest(con.conkey)  WITH ORDINALITY ck(k, i) ON true
    JOIN unnest(con.confkey) WITH ORDINALITY rk(k, i) ON rk.i = ck.i
    JOIN pg_attribute a  ON a.attrelid  = t.oid  AND a.attnum  = ck.k
    JOIN pg_attribute ra ON ra.attrelid = rt.oid AND ra.attnum = rk.k
),
uks AS (
    SELECT t.relname AS tabla, con.conname AS nombre,
           array_agg(a.attname ORDER BY k.i) AS columnas
    FROM t
    JOIN pg_constraint con ON con.conrelid = t.oid AND con.contype = 'u'
    JOIN unnest(con.conkey) WITH ORDINALITY k(attnum, i) ON true
    JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum = k.attnum
    GROUP BY t.relname, con.conname
),
cks AS (
    SELECT t.relname AS tabla, con.conname AS nombre, pg_get_constraintdef(con.oid) AS definicion
    FROM t JOIN pg_constraint con ON con.conrelid = t.oid AND con.contype = 'c'
),
idx AS (
    SELECT tablename AS tabla, indexname AS nombre, indexdef AS definicion
    FROM pg_indexes WHERE schemaname = 'public'
),
excl AS (
    SELECT t.relname AS tabla, con.conname AS nombre, pg_get_constraintdef(con.oid) AS definicion
    FROM t JOIN pg_constraint con ON con.conrelid = t.oid AND con.contype = 'x'
)
SELECT json_build_object(
  'generated_at', now(),
  'database', current_database(),
  'server_version', current_setting('server_version'),
  'tables', (
    SELECT json_agg(json_build_object(
      'name', t.relname,
      'comment', obj_description(t.oid, 'pg_class'),
      'rows', COALESCE((SELECT s.n_live_tup FROM pg_stat_user_tables s WHERE s.relid = t.oid), 0),
      'columns', (SELECT json_agg(json_build_object(
                    'order', c.orden, 'name', c.columna, 'type', c.tipo,
                    'notNull', c.no_nulo, 'default', c.por_defecto,
                    'identity', NULLIF(c.identidad, ''),
                    'generated', NULLIF(c.generada, ''),
                    'comment', c.comentario) ORDER BY c.orden)
                  FROM cols c WHERE c.tabla = t.relname),
      'pk', (SELECT json_agg(p.columna) FROM pks p WHERE p.tabla = t.relname),
      'fks', (SELECT json_agg(json_build_object(
                    'name', f.nombre, 'column', f.columna,
                    'refTable', f.tabla_ref, 'refColumn', f.columna_ref,
                    'onDelete', CASE f.on_delete WHEN 'c' THEN 'CASCADE' WHEN 'r' THEN 'RESTRICT'
                                                 WHEN 'n' THEN 'SET NULL' WHEN 'd' THEN 'SET DEFAULT'
                                                 ELSE 'NO ACTION' END))
                  FROM fks f WHERE f.tabla = t.relname),
      'uniques', (SELECT json_agg(json_build_object('name', u.nombre, 'columns', u.columnas))
                  FROM uks u WHERE u.tabla = t.relname),
      'checks', (SELECT json_agg(json_build_object('name', k.nombre, 'definition', k.definicion))
                 FROM cks k WHERE k.tabla = t.relname),
      'excludes', (SELECT json_agg(json_build_object('name', e.nombre, 'definition', e.definicion))
                   FROM excl e WHERE e.tabla = t.relname),
      'indexes', (SELECT json_agg(json_build_object('name', i.nombre, 'definition', i.definicion))
                  FROM idx i WHERE i.tabla = t.relname)
    ) ORDER BY t.relname)
    FROM t
  )
) AS doc;
