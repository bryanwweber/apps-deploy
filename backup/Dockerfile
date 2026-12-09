ARG DOCKER_VOLUME_BACKUP_VERSION
FROM offen/docker-volume-backup:${DOCKER_VOLUME_BACKUP_VERSION}

RUN apk add --no-cache openssh-client-default rsync

COPY ssh_config /etc/ssh/rsync-net.conf
COPY known_hosts /etc/ssh/rsync-net-known-hosts
COPY --chmod=0755 upload-backup.sh /usr/local/bin/upload-backup
