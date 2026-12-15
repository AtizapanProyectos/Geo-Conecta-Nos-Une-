# Integracion de la version de geoconecta-art

Origen: https://github.com/geoconecta-art/Geo-conecta

Revision comparada: `4350823d3b8edde2ae54de948407da063ab7f927` (main).
Base de nuestro despliegue: `82ba966`.

## Funcionalidad incorporada

- Buscador de inventarios: usa `id`, compatible con la serializacion de MongoDB
  Laravel 5, para construir identificadores y enlaces de inventarios/datos.
  La version de origen devuelve las categorias Inventarios y Datos y desactiva
  los mapas en este buscador. Se integra ese comportamiento.
- Mapas: metodo `inventories()` para consultar los inventarios referenciados en
  `plans`; un mapa sin referencias devuelve una consulta sin resultados.
- Geovisor: token CSRF en su plantilla principal para las peticiones del cliente.
- Roles y permisos: los tres archivos de `patches/vendor/` y su instalador se
  reaplican despues de generar el autoload de Composer. Asi sobreviven a una
  instalacion limpia del contenedor. No se requiere editar vendor manualmente.

## Compatibilidad con nuestro despliegue

Se conservan Dockerfile, arranque Apache con prefork, puerto dinamico, volumen
`/data`, rutas de salud y configuracion de MongoDB/servicios mediante variables.
Tambien se conservan los modulos e imagenes existentes que el origen elimina;
esas eliminaciones no son necesarias para incorporar las funciones anteriores.

Las otras diferencias en las vistas de mapas y UtilsController son claves
incrustadas frente a nuestras referencias a variables: se mantienen nuestras
referencias y no se importan las claves del repositorio externo.

No cambian las versiones de dependencias, las rutas principales, las migraciones
ni el JavaScript del mapa. La integracion no importa ni modifica documentos de
la base de Railway.

El archivo de catastro activo es identico al objeto LFS del origen:
`872e8c82dd21d9d8c02acd0923c4471adf243e7eee768a50566180d364b1bd6f`.
Se conserva el GeoJSON real que ya tenemos, evitando reemplazarlo por un puntero
LFS. Los archivos cartograficos auxiliares de 2026 no estan referenciados por
cambios funcionales de esta revision y no se incorporan como una nueva base.

Se excluyen los directorios de recuperacion de MongoDB del contexto Docker.

## Validacion

Resultado local: construccion Docker correcta, parches aplicados durante Composer,
compilacion Vite y cache de vistas correctas, Apache prefork iniciado y respuestas
HTTP 200 en `/healthz` y `/login`. La prueba de integracion termino con
`INTEGRACION_OK`, usando MongoDB local y datos sinteticos.

Prueba de integracion reproducible: `tests/integration/upstream-functionalities.php`.
Exige `APP_ENV=testing` y una base nueva con prefijo `geoconecta_integration_`.
Comprueba asignacion de roles, herencia de permisos, inventarios asociados al
mapa, autenticacion del buscador, filtro de area, identificadores/enlaces de los
resultados y la ruta de salud. Al terminar elimina solo su base temporal.

La prueba requiere MongoDB local y las dependencias instaladas. No se ejecuta
contra la base geoconecta de Railway. La impresion visual y Google Maps siguen
requiriendo una comprobacion manual con un usuario real y sus claves de APIs.
