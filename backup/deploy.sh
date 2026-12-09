#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")"

key_ref=${RSYNC_NET_SSH_KEY_REF:-'op://App Deployment/Rsync.net Backup SSH Key/private key?ssh-format=openssh'}
: "${RSYNC_NET_KNOWN_HOSTS:?Set the RSYNC_NET_KNOWN_HOSTS GitHub deploy environment secret}"

docker compose build

private_key=$(op read "$key_ref")
: "${private_key:?1Password returned an empty SSH key}"
RSYNC_NET_SSH_KEY="$private_key"$'\n' \
    RSYNC_NET_KNOWN_HOSTS="${RSYNC_NET_KNOWN_HOSTS%$'\n'}"$'\n' \
    docker compose up --detach --no-build --force-recreate
