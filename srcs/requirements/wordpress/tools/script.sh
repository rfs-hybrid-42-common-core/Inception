#!/bin/sh

set -e

DB_PASSWORD=$(tr -d '\r\n' < /run/secrets/db_password)
WP_ADMIN_PASSWORD=$(tr -d '\r\n' < /run/secrets/wp_admin_password)
WP_USER_PASSWORD=$(tr -d '\r\n' < /run/secrets/wp_user_password)
REDIS_PASSWORD=$(tr -d '\r\n' < /run/secrets/redis_password)

if [ ! -f "/var/www/html/wp-includes/version.php" ]; then
    wp core download --allow-root
fi

if [ ! -f "/var/www/html/wp-config.php" ]; then
    wp config create \
        --dbname="$DB_NAME" \
        --dbuser="$DB_USER" \
        --dbpass="$DB_PASSWORD" \
        --dbhost="mariadb:3306" \
        --allow-root
fi

if ! wp core is-installed --allow-root; then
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

if ! wp config has WP_REDIS_HOST --allow-root; then
    wp config set WP_REDIS_HOST "redis" --allow-root
    wp config set WP_REDIS_PORT 6379 --raw --allow-root
    wp config set WP_REDIS_PASSWORD "$REDIS_PASSWORD" --allow-root --path=/var/www/html --quiet
    wp config set WP_CACHE true --raw --allow-root
fi

if ! wp plugin is-installed redis-cache --allow-root; then
    wp plugin install redis-cache --activate --allow-root
elif ! wp plugin is-active redis-cache --allow-root; then
    wp plugin activate redis-cache --allow-root
fi

if [ ! -f "/var/www/html/wp-content/object-cache.php" ]; then
    wp redis enable --allow-root
fi

chown -R nobody:nobody /var/www/html
chmod -R g+w /var/www/html
find /var/www/html -type d -exec chmod g+s {} +

exec php-fpm84 -F
