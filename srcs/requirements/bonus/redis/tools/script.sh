#!/bin/sh

set -e

REDIS_PASSWORD=$(tr -d '\r\n' < /run/secrets/redis_password)

cp /etc/redis.conf /tmp/redis.conf
chmod 600 /tmp/redis.conf
printf '\nrequirepass "%s"\n' "$REDIS_PASSWORD" >> /tmp/redis.conf

exec redis-server /tmp/redis.conf
