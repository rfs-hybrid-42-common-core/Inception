FROM alpine:3.24.4

RUN apk add --no-cache \
        php84 \
        php84-mysqli \
        php84-session \
        php84-openssl \
        php84-ctype \
        curl && \
    mkdir -p /var/www/html/adminer && \
    curl -sSL https://github.com/vrana/adminer/releases/download/v6.3.1/adminer-6.3.1-mysql-en.php \
        -o /var/www/html/adminer/index.php && \
    chown -R nobody:nobody /var/www/html

USER nobody

EXPOSE 8080

ENTRYPOINT ["php84", "-S", "0.0.0.0:8080", "-t", "/var/www/html"]
