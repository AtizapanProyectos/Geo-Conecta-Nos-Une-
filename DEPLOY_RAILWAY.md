# Geo Conecta en Railway

## Que contiene este proyecto

Laravel 12 / PHP 8.3, MongoDB, vistas Blade y JavaScript de Google Maps.
Incluye inventarios, planeaciones, registros geograficos, geovisor, dibujo de
poligonos, impresion, exportaciones PDF/Excel y usuarios con roles.
Los recursos de Vite se construyen con Node. Apache sirve public/.
No requiere MySQL, ni ejecutar migraciones SQL, ni un worker para la configuracion sync.

## 1. GitHub

Repositorio destino: https://github.com/AtizapanProyectos/Geo-Conecta-Nos-Une-.git

La carpeta publicada debe contener artisan, composer.json y Dockerfile en la raiz.
No publicar .env, vendor, node_modules, data, CSV de usuarios ni respaldos ZIP/TAR.
El historial antiguo contiene claves incrustadas: usar la copia de publicacion limpia.
Las claves antiguas se conservan unicamente en el .env local; renovar las claves
expuestas anteriormente y configurar las nuevas en Railway.

## 2. Crear proyecto y MongoDB

1. Ingresar en https://railway.com con la cuenta nueva.
2. New Project > Empty Project. Nombrar el proyecto Geo Conecta.
3. New > Database > MongoDB. Mantener el nombre del servicio MongoDB.
4. Esperar que MongoDB este activo. Confirmar que tenga volumen en /data/db.
5. New > GitHub Repo > seleccionar AtizapanProyectos/Geo-Conecta-Nos-Une-.
   Si no aparece, dar acceso al repositorio a la integracion GitHub de Railway.
6. Seleccionar rama main. Root Directory: / (la copia publicada ya tiene el codigo en la raiz).
7. Railway detecta Dockerfile. Dejar Build Command y Start Command sin overrides.
   El primer intento puede fallar hasta completar las variables; es esperado.

## 3. Archivos y variables

1. En el servicio de la aplicacion, agregar un volumen montado en /data.
   No montarlo sobre /var/www/html: ocultaria el codigo.
2. En Settings > Networking > Generate Domain, usar puerto 8080.
3. En Variables > Raw Editor, pegar deploy/railway.env.example.
4. Reemplazar APP_URL por el dominio HTTPS generado.
5. Generar APP_KEY localmente con php artisan key:generate --show. Copiar el
   resultado directamente a Railway. Mantener esa misma clave entre despliegues.
6. DB_URI debe ser una referencia a MONGO_URL del servicio MongoDB. Si lo
   renombraste, ajustar el nombre dentro de ${{MongoDB.MONGO_URL}}.
7. Completar las claves de servicios. Browser key de Google: autorizar el nuevo
   dominio como HTTP referrer y activar Maps JavaScript API y los servicios Places
   usados por el proyecto. Server key: activar Maps Static API para impresion.
   Revisar facturacion y restricciones en Google Cloud. No restringir la clave
   del servidor mediante HTTP referrers. Configurar reCAPTCHA para el dominio nuevo
   si se utiliza el formulario publico.
8. Agregar healthcheck /healthz en Settings > Deploy y desplegar.

El arranque prepara carpetas persistentes para storage, public/img, public/images
y public/csv. Los archivos locales subidos por usuarios no se publican en GitHub:
hay que copiarlos al volumen si se quieren conservar. No se ejecutan migraciones,
seeders ni restauraciones automaticamente. La aplicacion y MongoDB necesitan
volumenes distintos. Revisar capacidad y costos del plan de Railway.

## 4. Restaurar la base anterior

Existen dos directorios WiredTiger locales: geo1/data y geo1/data/db. No son
respaldos mongodump, y pueden representar bases de fechas distintas. Los CSV
de geoconecta_bd son de julio de 2025 y no garantizan tipos BSON, relaciones,
indices ni los datos mas recientes. No importarlos masivamente como si fueran
una copia fiel de MongoDB.

Procedimiento recomendado:

Revision local: los metadatos FTDC de ambos directorios indican MongoDB 8.2.3.
data/db tiene actividad hasta el 21 de junio de 2026; data hasta abril de 2026.
Empezar por data/db, comprobando los documentos antes de elegirlo definitivamente.
Con Docker Desktop y el motor Linux listos, el helper copia el respaldo, inicia
mongo:8.2.3 sin publicar puertos y genera un mongodump privado:

```powershell
./deploy/Recover-LocalMongo.ps1 -SourcePath '../geo1/data/db'
```

Ejecutarlo desde la carpeta publicacion-github. Los originales no se modifican.
La salida queda en recuperacion-mongo-FECHA/backup/geoconecta.archive.gz.
El helper no fue ejecutado todavia porque el motor Docker Linux no estaba disponible.

1. Si la base antigua todavia funciona, exportarla con mongodump. Es preferible
   a recuperar los archivos WiredTiger.
2. Si solo quedan archivos, iniciar Docker Desktop. Hacer una copia de cada
   directorio completo y trabajar sobre las copias, nunca sobre los originales.
   Averiguar la version de MongoDB que los creo (logs/imagen antigua); no basta
   la version de WiredTiger para elegirla. No iniciar con mongo:latest.
3. Arrancar la version compatible de MongoDB con la copia montada en /data/db,
   en un contenedor local aislado y puerto ligado a 127.0.0.1.
4. Revisar colecciones, numero de documentos y fechas en ambas copias para elegir
   la base correcta. Exportar geoconecta usando mongodump --db geoconecta
   --archive=geoconecta.archive.gz --gzip.
5. Habilitar temporalmente Settings > Networking > Public Access/TCP Proxy en el
   servicio MongoDB de Railway. Obtener MONGO_PUBLIC_URL (no MONGO_URL interna).
6. Restaurar con MongoDB Database Tools desde tu computadora:

   ```powershell
   # MONGO_PUBLIC_URL debe estar en el entorno de esta terminal; no subirla a Git.
   mongorestore --uri="$env:MONGO_PUBLIC_URL" --archive="geoconecta.archive.gz" --gzip --nsInclude="geoconecta.*" --stopOnError
   ```

   Ejecutar solo contra la base nueva vacia. No usar --drop. Si falla a medias,
   revisar los errores antes de repetir para evitar duplicados.
7. Comparar colecciones, documentos e indices; comprobar usuario y roles.
8. Desactivar el acceso publico de MongoDB despues de restaurar.

Si solo hay CSV, hace falta una importacion especifica que reconstruya ObjectId,
arrays y geometria. No reemplazar este paso por php artisan migrate.

## 5. Comprobaciones finales

- /healthz responde 200: confirma arranque HTTP, no conexion de la base.
- Abrir /login e iniciar sesion con un usuario restaurado.
- Abrir geovisor, comprobar limite municipal, colonias y lotes.
- Crear/editar un registro, dibujar un poligono y recargar para comprobar persistencia.
- Imprimir el mapa y exportar PDF/Excel; comprobar imagen de Maps Static API.
- Subir una imagen, redesplegar y comprobar que siga disponible en el volumen.
- Revisar logs de Railway y copias de seguridad de ambos volumenes.

## Limites de la preparacion local

Se validaron arranque Laravel, rutas, compilacion Vite, cache de vistas y requisitos
PHP. Docker Desktop no estaba iniciado; falta comprobar la construccion Docker
y el flujo completo con la base restaurada. Composer aviso de vulnerabilidades
en dependencias heredadas: las versiones se conservan para evitar mezclar una
actualizacion mayor con la migracion. Planear su actualizacion y pruebas antes
de exponer el sistema a usuarios finales.

Documentacion oficial consultada:
- https://railway.com/guides/laravel
- https://docs.railway.com/databases/mongodb
- https://docs.railway.com/volumes/reference
