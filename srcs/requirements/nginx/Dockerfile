FROM alpine:3.24.4

RUN apk add --no-cache nginx openssl && \
    mkdir -p /etc/nginx/ssl /run/nginx

COPY --chmod=644 ./conf/default.conf /etc/nginx/http.d/default.conf
COPY --chmod=755 ./tools/script.sh /usr/local/bin/script.sh

EXPOSE 443

ENTRYPOINT ["/usr/local/bin/script.sh"]
