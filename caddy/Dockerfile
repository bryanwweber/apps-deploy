ARG CADDY_VERSION
FROM caddy:${CADDY_VERSION}-builder-alpine AS builder
ARG CADDY_DNS_NAMECHEAP_VERSION

RUN xcaddy build \
    --with github.com/caddy-dns/namecheap@v${CADDY_DNS_NAMECHEAP_VERSION}

FROM caddy:${CADDY_VERSION}-alpine AS final

COPY --from=builder /usr/bin/caddy /usr/bin/caddy
COPY ./conf/Caddyfile /etc/caddy/Caddyfile

RUN NAMECHEAP_API_KEY=placeholder NAMECHEAP_API_USER=placeholder PUBLIC_CLIENT_IP=192.0.2.1 \
    caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
