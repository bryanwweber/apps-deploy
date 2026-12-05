#!/bin/bash
set -euo pipefail

test -x /usr/bin/docker
docker compose version >&2
docker buildx version >&2
jq --version >&2
bash -n versions.sh

declare -A pins
for name in ATUIN_VERSION KARAKEEP_VERSION KOSYNCSERVER_VERSION READECK_VERSION \
    TAILSCALE_VERSION POSTGRES_VERSION FORGEJO_VERSION; do
    unset "$name"
    pins[$name]=$(sed -nE "s/^export ${name}=([^[:space:]#]+).*/\\1/p" versions.sh)
done
for name in CADDY_VERSION CADDY_DNS_NAMECHEAP_VERSION CALIBRE_VERSION UBUNTU_VERSION; do
    unset "$name"
    pins[$name]=$(sed -nE "/^variable \"${name}\"[[:space:]]*\\{/,/^}/s/^[[:space:]]*default[[:space:]]*=[[:space:]]*\"([^\"]+)\".*$/\\1/p" docker-bake.hcl)
done
bake=$(docker buildx bake --progress quiet --file docker-bake.hcl --print caddy calibre)
# shellcheck source=versions.sh
source ./versions.sh
for name in "${!pins[@]}"; do
    if [[ -z ${pins[$name]} || ${!name-} != "${pins[$name]}" ]]; then
        printf 'Expected %s=%s, got %s\n' "$name" "${pins[$name]}" "${!name-}" >&2
        exit 1
    fi
done

caddy_image="ghcr.io/bryanwweber/caddy:${CADDY_VERSION}-${CADDY_DNS_NAMECHEAP_VERSION}"
calibre_image="ghcr.io/bryanwweber/calibre:${CALIBRE_VERSION}-${UBUNTU_VERSION}"
postgres_image="postgres:${POSTGRES_VERSION}"
tailscale_image="ghcr.io/tailscale/tailscale:${TAILSCALE_VERSION}"

jq -e \
    --arg caddy_image "$caddy_image" --arg calibre_image "$calibre_image" \
    --arg caddy "${pins[CADDY_VERSION]}" --arg namecheap "${pins[CADDY_DNS_NAMECHEAP_VERSION]}" \
    --arg calibre "${pins[CALIBRE_VERSION]}" --arg ubuntu "${pins[UBUNTU_VERSION]}" '
    .target.caddy.args.CADDY_VERSION == $caddy and
    .target.caddy.args.CADDY_DNS_NAMECHEAP_VERSION == $namecheap and
    .target.calibre.args.CALIBRE_VERSION == $calibre and
    .target.calibre.args.UBUNTU_VERSION == $ubuntu and
    (.target.caddy.tags | index($caddy_image) != null) and
    (.target.calibre.tags | index($calibre_image) != null)
    ' <<< "$bake" > /dev/null

export TS_AUTHKEY=dummy PUBLIC_CLIENT_IP=192.0.2.1
export NAMECHEAP_API_KEY=dummy NAMECHEAP_API_USER=dummy
export CALIBRE_LIBRARY=/tmp/calibre-library
export ATUIN_DB_NAME=dummy ATUIN_DB_USERNAME=dummy ATUIN_DB_PASSWORD=dummy
export FORGEJO_DB_NAME=dummy FORGEJO_DB_USERNAME=dummy FORGEJO_DB_PASSWORD=dummy
export READECK_DB_NAME=dummy READECK_DB_USERNAME=dummy READECK_DB_PASSWORD=dummy
export OPENAI_API_KEY=dummy NEXTAUTH_SECRET=dummy MEILI_MASTER_KEY=dummy

docker compose --profile karakeep config --quiet
docker compose --profile karakeep config --images | LC_ALL=C sort -u
services=$(docker compose --profile karakeep config --format json)

for mapping in \
    "atuin=ghcr.io/atuinsh/atuin:${ATUIN_VERSION}" \
    "caddy=$caddy_image" "calibre=$calibre_image" \
    "forgejo=codeberg.org/forgejo/forgejo:${FORGEJO_VERSION}" \
    "karakeep=ghcr.io/karakeep-app/karakeep:${KARAKEEP_VERSION}" \
    "kosyncserver=ghcr.io/bryanwweber/kosyncserver:${KOSYNCSERVER_VERSION}" \
    "readeck=codeberg.org/readeck/readeck:${READECK_VERSION}" \
    "atuin-db=$postgres_image" "forgejo-db=$postgres_image" "readeck-db=$postgres_image" \
    "ts-atuin=$tailscale_image" "ts-caddy=$tailscale_image" "ts-calibre=$tailscale_image" \
    "ts-forgejo=$tailscale_image" "ts-karakeep=$tailscale_image" \
    "ts-kosyncserver=$tailscale_image" "ts-readeck=$tailscale_image"; do
    service=${mapping%%=*}
    expected=${mapping#*=}
    actual=$(jq -r --arg service "$service" '.services[$service].image' <<< "$services")
    if [[ $actual != "$expected" ]]; then
        printf 'Expected %s to use %s, got %s\n' "$service" "$expected" "$actual" >&2
        exit 1
    fi
done
