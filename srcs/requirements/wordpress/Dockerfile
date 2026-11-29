FROM alpine:3.24.4

RUN apk add --no-cache \
        php84 \
        php84-fpm \
        php84-mysqli \
        php84-phar \
        php84-iconv \
        php84-mbstring \
        php84-curl \
        php84-openssl \
        php84-dom \
        php84-xml \
        php84-ctype \
        php84-tokenizer \
        php84-session \
        php84-fileinfo \
        php84-exif \
        php84-gd \
        php84-intl \
        php84-zip \
	php84-pecl-redis \
        curl && \
    ln -sf /usr/bin/php84 /usr/bin/php && \
    sed -i 's/memory_limit = 128M/memory_limit = 256M/' /etc/php84/php.ini && \
    curl -sSL https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar -o /usr/local/bin/wp && \
    chmod +x /usr/local/bin/wp && \
    mkdir -p /var/www/html && \
    chown -R nobody:nobody /var/www/html

COPY --chmod=644 ./conf/www.conf /etc/php84/php-fpm.d/www.conf
COPY --chmod=755 ./tools/script.sh /usr/local/bin/script.sh

WORKDIR /var/www/html

EXPOSE 9000

ENTRYPOINT ["/usr/local/bin/script.sh"]
