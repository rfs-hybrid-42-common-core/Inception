#!/bin/sh

set -e

DB_PASSWORD=$(tr -d '\r\n' < /run/secrets/db_password)
WP_ADMIN_PASSWORD=$(tr -d '\r\n' < /run/secrets/wp_admin_password)
WP_USER_PASSWORD=$(tr -d '\r\n' < /run/secrets/wp_user_password)

if [ ! -f "/var/www/html/wp-config.php" ]; then

    wp core download --allow-root

    wp config create \
        --dbname="$DB_NAME" \
        --dbuser="$DB_USER" \
        --dbpass="$DB_PASSWORD" \
        --dbhost="mariadb:3306" \
        --allow-root

    wp core install \
        --url="$WP_URL" \
        --title="$WP_TITLE" \
        --admin_user="$WP_ADMIN_USER" \
    	--admin_password="$WP_ADMIN_PASSWORD" \
	--admin_email="$WP_ADMIN_EMAIL" \
	--skip-email \
	--allow-root

    wp user create "$WP_USER" "$WP_USER_EMAIL" \
	--role=author \
	--user_pass="$WP_USER_PASSWORD" \
	--allow-root

fi

chown -R nobody:nobody /var/www/html

exec php-fpm84 -F
