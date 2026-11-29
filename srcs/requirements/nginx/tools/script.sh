#!/bin/sh

set -e

if [ ! -f "/etc/nginx/ssl/inception.crt" ]; then

    openssl req -x509 -nodes -days 365 \
        -newkey rsa:2048 \
        -keyout /etc/nginx/ssl/inception.key \
        -out /etc/nginx/ssl/inception.crt \
        -subj "/C=PT/ST=Porto/L=Porto/O=42/OU=42Porto/CN=$DOMAIN_NAME"

fi

sed -i 's/\$DOMAIN_NAME/'"$DOMAIN_NAME"'/g' /etc/nginx/http.d/default.conf

exec nginx -g "daemon off;"
