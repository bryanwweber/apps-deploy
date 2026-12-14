group "default" {
  targets = ["calibre", "caddy"]
}

target "docker-metadata-action" {}

variable "CADDY_VERSION" {
  # renovate: datasource=github-releases depName=caddyserver/caddy
  default = "2.11.9"
}

variable "CADDY_DNS_NAMECHEAP_VERSION" {
  # renovate: datasource=github-tags depName=caddy-dns/namecheap
  default = "1.0.0"
}

variable "CADDY_CONFIG_REVISION" {
  # sha256sum caddy/Dockerfile caddy/conf/Caddyfile | sha256sum | cut -c1-12
  default = "a809096b9905"
}

variable "CALIBRE_VERSION" {
  # renovate: datasource=github-releases depName=kovidgoyal/calibre
  default = "9.20.0"
}

variable "UBUNTU_VERSION" {
  # renovate: datasource=docker depName=ubuntu
  default = "resolute-20261123"
}

target "caddy" {
  inherits = [ "docker-metadata-action" ]
  context = "caddy"
  dockerfile = "Dockerfile"
  args = {
    "CADDY_VERSION" = "${CADDY_VERSION}"
    "CADDY_DNS_NAMECHEAP_VERSION" = "${CADDY_DNS_NAMECHEAP_VERSION}"
  }
  tags = [ "ghcr.io/bryanwweber/caddy:${CADDY_VERSION}-${CADDY_DNS_NAMECHEAP_VERSION}-${CADDY_CONFIG_REVISION}", "ghcr.io/bryanwweber/caddy:latest" ]
  platforms = [ "linux/amd64", "linux/arm64" ]
  attest = [
    {
      type = "provenance"
      mode = "max"
    },
    {
      type = "sbom"
    }
  ]
}

target "calibre" {
  inherits = [ "docker-metadata-action" ]
  context = "calibre"
  dockerfile = "Dockerfile"
  args = {
    "CALIBRE_VERSION" = "${CALIBRE_VERSION}"
    "UBUNTU_VERSION" = "${UBUNTU_VERSION}"
  }
  tags = [ "ghcr.io/bryanwweber/calibre:${CALIBRE_VERSION}-${UBUNTU_VERSION}", "ghcr.io/bryanwweber/calibre:latest" ]
  platforms = [ "linux/amd64", "linux/arm64" ]
  labels = {
    "org.opencontainers.image.description" = "This image runs a Calibre server for managing eBooks."
    "org.opencontainers.image.licenses": "GPL-3.0"
    "org.opencontainers.image.title": "Calibre"
  }
  attest = [
    {
      type = "provenance"
      mode = "max"
    },
    {
      type = "sbom"
    }
  ]
}
