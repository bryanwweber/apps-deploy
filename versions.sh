#!/bin/bash
# Read the version pins for images built with Docker Bake.
while IFS='|' read -r key value; do
    export "${key}=${value}"
done < <(/usr/bin/docker buildx bake --progress quiet --file docker-bake.hcl --print \
    | jq -r '.target[] | .args | to_entries[] | "\(.key)|\(.value)"')
# renovate: datasource=github-releases depName=atuinsh/atuin
export ATUIN_VERSION=18.28.0
# renovate: datasource=github-releases depName=offen/docker-volume-backup
export DOCKER_VOLUME_BACKUP_VERSION=v2.51.0
# renovate: datasource=docker depName=ghcr.io/bryanwweber/ebook-manager
export EBOOK_MANAGER_VERSION=v1.0.0
# renovate: datasource=docker depName=ghcr.io/syncthing/syncthing
export SYNCTHING_VERSION=2.2.0
export KARAKEEP_VERSION=0.31.0
# renovate: datasource=docker depName=ghcr.io/bryanwweber/kosyncserver
export KOSYNCSERVER_VERSION=1.2.1
# renovate: datasource=forgejo-releases depName=readeck/readeck
export READECK_VERSION=0.23.6
# renovate: datasource=github-releases depName=tailscale/tailscale
export TAILSCALE_VERSION=v1.106.5
# renovate: datasource=docker depName=postgres
export POSTGRES_VERSION=18.7
# renovate: datasource=forgejo-releases depName=forgejo/forgejo
export FORGEJO_VERSION=15.0.13
