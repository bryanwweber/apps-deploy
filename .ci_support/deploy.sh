#!/usr/bin/env bash
set -euo pipefail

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
