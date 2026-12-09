#!/usr/bin/env bash
set -euo pipefail

source ./versions.sh

: "${RSYNC_NET_KNOWN_HOSTS:?Set the RSYNC_NET_KNOWN_HOSTS GitHub deploy environment secret}"
docker compose pull --quiet

backup_key=$(op read "op://App Deployment/Rsync.net Backup SSH Key/private key?ssh-format=openssh")
: "${backup_key:?1Password returned an empty SSH key}"
printf -v backup_key '%s\n' "$backup_key"
printf -v RSYNC_NET_KNOWN_HOSTS '%s\n' "$RSYNC_NET_KNOWN_HOSTS"

# Let any scheduled backup finish before stopping the apps.
docker compose stop backup
docker compose down
RSYNC_NET_SSH_KEY="$backup_key" docker compose up --detach --wait --wait-timeout 30
