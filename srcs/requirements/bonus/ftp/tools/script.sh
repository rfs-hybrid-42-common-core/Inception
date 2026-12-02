#!/bin/sh

set -e

FTP_PASSWORD=$(tr -d '\r\n' < /run/secrets/ftp_password)

if ! id "$FTP_USER" >/dev/null 2>&1; then
    adduser -D -h /var/www/html -s /bin/sh "$FTP_USER"
    echo "$FTP_USER:$FTP_PASSWORD" | chpasswd
fi

addgroup "$FTP_USER" nobody 2>/dev/null || true

echo "$FTP_USER" > /etc/vsftpd/vsftpd.userlist

exec /usr/sbin/vsftpd /etc/vsftpd/vsftpd.conf
