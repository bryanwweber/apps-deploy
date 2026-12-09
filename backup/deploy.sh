#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")"

key_ref=${RSYNC_NET_SSH_KEY_REF:-'op://App Deployment/Rsync.net Backup SSH Key/private key?ssh-format=openssh'}
known_hosts=$(cat known_hosts)
: "${known_hosts:?Add a verified rsync.net host key to backup/known_hosts}"

docker compose build

private_key=$(op read "$key_ref")
: "${private_key:?1Password returned an empty SSH key}"
RSYNC_NET_SSH_KEY="$private_key"$'\n' \
    RSYNC_NET_KNOWN_HOSTS="$known_hosts"$'\n' \
    docker compose up --detach --no-build --force-recreate
