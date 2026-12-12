# Réplica de solo lectura en MongoDB

Copia navegable de `ado_final` (PostgreSQL 18) a MongoDB, **sin modificar el origen**.
PostgreSQL sigue siendo la fuente de verdad; MongoDB es una réplica para consulta.

## Estado actual

| Dato | Valor |
|---|---|
| MongoDB local | `mongodb://127.0.0.1:27017` (mongod 8.0.5 en `~/.local/opt/mongodb`, servicio `ado-mongo`) |
| Base | `ado_final` |
| Colecciones | 30 + `_meta` |
| Documentos | **7,914,164** (idéntico a PostgreSQL, verificado) |
| Tamaño en disco | ~510 MB |
| mongosh | `~/.local/opt/mongosh/bin/mongosh` |

Verificación: `npm run verify` (compara `count(*)` de las 30 tablas con `countDocuments()`).

## Cómo verla

### Con mongosh

```bash
~/.local/opt/mongosh/bin/mongosh "mongodb://127.0.0.1:27017/ado_final"
```

```javascript
db.getCollectionNames().length                  // 31 (30 tablas + _meta)
db.boleto.findOne()
db.corrida.find({ estado: "programada" }).limit(3)
db.getCollection("cliente").countDocuments()    // 2000
db._meta.findOne()
```

### Con MongoDB Compass (instalado)

Compass 1.46.3 está instalado sin privilegios en `~/.local/opt/compass` y aparece en el menú de
aplicaciones como **MongoDB Compass**. El servidor escucha en el puerto estándar **27017**, así que
basta abrir Compass y pulsar *Connect* (New Connection → `mongodb://127.0.0.1:27017`).

### DBeaver Community

El paquete Arch de DBeaver 26.2.5 **no incluye la extensión de MongoDB** (solo trae PostgreSQL,
MySQL y otros). Para ver MongoDB dentro de DBeaver haría falta instalar esa extensión, lo que
requiere permisos de administrador o una copia de DBeaver en el HOME. Mientras tanto:
PostgreSQL se administra en DBeaver y la réplica MongoDB en Compass.

## Sincronizar

```bash
cd mirror
npm run sync                    # todas las tablas, recreando colecciones
npm run sync -- --append        # sin borrar (reanudable)
npm run sync -- --only boleto,cliente
npm run sync -- --skip disponibilidad,asiento   # omite las tablas de millones de filas
npm run verify
```

## Usar tu suscripción (MongoDB Atlas)

La réplica se puede enviar a tu clúster sin cambiar el código: solo se apunta `MONGO_URI` al
cluster. **No escribas la cadena de conexión en el chat ni en el repositorio.**

1. Crea el archivo de secretos (no se versiona):

   ```bash
   mkdir -p ~/.config/ado
   install -m 600 /dev/null ~/.config/ado/mongo.env
   ${EDITOR:-nano} ~/.config/ado/mongo.env
   ```

   Contenido (una línea, con tu usuario y clúster reales):

   ```text
   MONGO_URI=mongodb+srv://USUARIO:CONTRASEÑA@TU-CLUSTER.mongodb.net/?retryWrites=true&w=majority
   ```

2. En Atlas → **Network Access**, añade tu IP pública (o `0.0.0.0/0` solo para pruebas).
3. Comprueba el tamaño: el conjunto completo ocupa **~510 MB**; el nivel **M0 (gratuito) tiene
   512 MB** y no cabe con índices. Para M0 usa el perfil reducido:

   ```bash
   MONGO_DB=ado_final MONGO_URI="$(grep '^MONGO_URI=' ~/.config/ado/mongo.env | cut -d= -f2-)" \
     node sync.mjs --skip disponibilidad,asiento,corrida_conductor
   ```

   Con M10 o superior, sincroniza todo.
4. Ejecuta:

   ```bash
   set -a; . ~/.config/ado/mongo.env; set +a
   node sync.mjs          # destino = tu clúster
   ```

## Mapeo de datos

| Origen | Destino |
|---|---|
| Tabla | Colección con el mismo nombre |
| Fila | Documento |
| PK simple | `_id` con el mismo valor (numérico o texto) |
| PK compuesta | `_id` = `"valor1|valor2"` |
| `NUMERIC` | `double` (redondeo a 2 decimales ya garantizado por el esquema) |
| `TIMESTAMP` / `DATE` | `Date` de BSON |
| `NULL` | `null` |

Se crean índices en las columnas de relación más usadas (`boleto.detalle_id`,
`detalle_carrito.reservacion_id`, `disponibilidad.asiento_id`, etc.).

## Límites (por diseño)

- **Solo lectura**: el script únicamente lee PostgreSQL y escribe en MongoDB.
- **No hay integridad referencial** en la réplica: las FK son solo valores.
- **No reemplaza** a PostgreSQL: la API, las transacciones y las 53 reglas de integridad siguen
  viviendo en PostgreSQL.
- Si cambias datos en PostgreSQL, vuelve a ejecutar `npm run sync` (recrea las colecciones).
