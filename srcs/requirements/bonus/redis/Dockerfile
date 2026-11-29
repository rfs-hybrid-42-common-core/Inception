FROM alpine:3.24.4

RUN apk add --no-cache redis

COPY --chmod=644 ./conf/redis.conf /etc/redis.conf
COPY --chmod=755 ./tools/script.sh /usr/local/bin/script.sh

USER redis

EXPOSE 6379

ENTRYPOINT ["/usr/local/bin/script.sh"]
