#!/usr/bin/env bash
set -euo pipefail

: "${CALIBRE_LIBRARY:?Set the Calibre library path}"
: "${EBOOK_ACTIVATION_XML:?Set activation.xml in 1Password}"
: "${EBOOK_DEVICE_XML:?Set device.xml in 1Password}"
: "${EBOOK_DEVICESALT:?Set devicesalt in 1Password}"
: "${RSYNC_NET_HOST:?Set the rsync.net hostname in 1Password}"
: "${RSYNC_NET_PATH:?Set the backup destination path in 1Password}"
: "${RSYNC_NET_USER:?Set the rsync.net username in 1Password}"
: "${RSYNC_NET_KNOWN_HOSTS:?Set the rsync.net known hosts entry in 1Password}"
: "${RSYNC_NET_SSH_KEY:?Set the rsync.net private key in 1Password}"
# OpenSSH expects a trailing newline in the private key file.
if [[ $RSYNC_NET_SSH_KEY != *$'\n' ]]; then
    RSYNC_NET_SSH_KEY+=$'\n'
fi

source ./versions.sh
docker compose pull --quiet

# Give the scheduler its shutdown grace period before stopping the apps.
docker compose stop backup
docker compose down
docker compose up --detach --wait --wait-timeout 30
