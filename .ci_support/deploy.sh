#!/usr/bin/env bash
set -euo pipefail

: "${RSYNC_NET_SSH_KEY:?Set the rsync.net private key in 1Password}"
printf -v backup_key '%s\n' "${RSYNC_NET_SSH_KEY%$'\n'}"
unset RSYNC_NET_SSH_KEY

source ./versions.sh
docker compose pull --quiet

# Let any scheduled backup finish before stopping the apps.
docker compose stop backup
docker compose down
RSYNC_NET_SSH_KEY="$backup_key" docker compose up --detach --wait --wait-timeout 30
