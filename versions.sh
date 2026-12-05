#!/bin/bash
# These versions are apps that aren't built locally and need to be specified.
# Caddy and Calibre versions are specified in the docker-bake.hcl configuration.
while IFS='|' read -r key value; do
    export "${key}=${value}"
done < <(/usr/bin/docker buildx bake --progress quiet --file docker-bake.hcl --print \
    | jq -r '.target[] | .args | to_entries[] | "\(.key)|\(.value)"')
# renovate: datasource=github-releases depName=atuinsh/atuin
export ATUIN_VERSION=18.22.0
# renovate: datasource=github-releases depName=karakeep-app/karakeep
export KARAKEEP_VERSION=0.31.0
# renovate: datasource=docker depName=ghcr.io/bryanwweber/kosyncserver
export KOSYNCSERVER_VERSION=1.2.1
# renovate: datasource=forgejo-releases depName=readeck/readeck
export READECK_VERSION=0.23.4
# renovate: datasource=github-releases depName=tailscale/tailscale
export TAILSCALE_VERSION=v1.104.7
# renovate: datasource=docker depName=postgres
export POSTGRES_VERSION=18.3
# renovate: datasource=forgejo-releases depName=forgejo/forgejo
export FORGEJO_VERSION=15.0.12
