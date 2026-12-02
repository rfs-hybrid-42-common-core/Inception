FROM alpine:3.24.4

RUN apk add --no-cache vsftpd && \
    mkdir -p /var/run/vsftpd/empty /var/www/html /etc/pam.d && \
    printf 'auth required pam_unix.so\naccount required pam_unix.so\n' > /etc/pam.d/vsftpd

COPY --chmod=644 ./conf/vsftpd.conf /etc/vsftpd/vsftpd.conf
COPY --chmod=755 ./tools/script.sh /usr/local/bin/script.sh

EXPOSE 21 21100-21110

ENTRYPOINT ["/usr/local/bin/script.sh"]
