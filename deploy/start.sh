#!/bin/sh
set -eu
cd /var/www/html
: "${APP_KEY:?Configura APP_KEY en Railway}"
: "${DB_URI:?Configura DB_URI con la referencia a MongoDB}"
: "${APP_URL:?Configura APP_URL con el dominio HTTPS}"
port="${PORT:-8080}"
case "$port" in ''|*[!0-9]*) echo 'PORT debe ser numerico' >&2; exit 1;; esac
sed -i "s/^Listen .*/Listen $port/" /etc/apache2/ports.conf
sed -i "s/<VirtualHost \*:8080>/<VirtualHost *:$port>/" /etc/apache2/sites-available/000-default.conf

# Reaplicar al arrancar: la comprobacion de build no cubre el entorno de ejecucion.
echo 'Geo Conecta: preparando Apache con MPM prefork (arranque v2)'
a2dismod mpm_event mpm_worker
a2enmod mpm_prefork
apache2ctl -t
apache2ctl -M | sed -n '/mpm_.*_module/p'

# Montar el volumen de Railway en /data. Copiar solo archivos ausentes.
mkdir -p /data/storage /data/public
cp -an storage/. /data/storage/
rm -rf storage
ln -s /data/storage storage
for dir in img images csv; do
    mkdir -p "/data/public/$dir"
    if [ -d "public/$dir" ] && [ ! -L "public/$dir" ]; then
        cp -an "public/$dir/." "/data/public/$dir/"
        rm -rf "public/$dir"
    fi
    ln -sfn "/data/public/$dir" "public/$dir"
done
mkdir -p storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs storage/app/public bootstrap/cache
chown -R www-data:www-data /data bootstrap/cache
php artisan config:clear
php artisan config:cache
php artisan view:cache
php artisan storage:link --force
exec apache2-foreground
