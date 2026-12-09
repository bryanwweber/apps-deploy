FROM offen/docker-volume-backup:v2.51.0

RUN apk add --no-cache openssh-client-default rsync

COPY ssh_config /etc/ssh/rsync-net.conf
COPY --chmod=0755 upload-backup.sh /usr/local/bin/upload-backup
