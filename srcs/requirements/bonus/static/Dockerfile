FROM alpine:3.24.4

RUN apk add --no-cache nginx && \
    mkdir -p /run/nginx /var/www/html

COPY --chmod=644 ./conf/default.conf /etc/nginx/http.d/default.conf
COPY ./site/ /var/www/html/

RUN chown -R nginx:nginx /var/www/html && \
    chmod -R a+rX /var/www/html

EXPOSE 8080

ENTRYPOINT ["nginx", "-g", "daemon off;"]
