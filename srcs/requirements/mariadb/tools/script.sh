#!/bin/sh

set -e

chown -R mysql:mysql /var/lib/mysql /run/mysqld

DB_ROOT_PASSWORD=$(tr -d '\r\n' < /run/secrets/db_root_password)
DB_PASSWORD=$(tr -d '\r\n' < /run/secrets/db_password)

if [ ! -d "/var/lib/mysql/mysql" ]; then

    mariadb-install-db --user=mysql --datadir=/var/lib/mysql --skip-test-db

    mariadbd --user=mysql --bootstrap << EOF
    USE mysql;
    FLUSH PRIVILEGES;
    ALTER USER 'root'@'localhost' IDENTIFIED BY '$DB_ROOT_PASSWORD';
    CREATE DATABASE IF NOT EXISTS \`$DB_NAME\`;
    CREATE USER IF NOT EXISTS '$DB_USER'@'%' IDENTIFIED BY '$DB_PASSWORD';
    GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO '$DB_USER'@'%';
    FLUSH PRIVILEGES;
EOF

fi

exec mariadbd --user=mysql --console
