# Keep Compose and Docker Bake versions current with Renovate

## Summary

Configure Renovate in the GitHub repository that owns the shell script and Bake file. Renovate will watch upstream GitHub Releases and open pull requests that update the version variables. Docker Compose will continue reading the exported variables, and GitHub Actions will continue building and publishing images.

## Renovate configuration

Add a `renovate.json` to the target repository. Use the hosted Mend Renovate GitHub App for this repository, or its existing Renovate installation if it already has one. Start with human-reviewed PRs and stable releases only.

Add a Renovate comment above each version assignment that should be managed. The comment maps the assignment to its upstream `owner/repo`. If the same upstream release drives both files, use the same `depName` in both places so Renovate can update them in one PR. [Renovate regex manager](https://docs.renovatebot.com/modules/manager/regex/) · [GitHub Releases datasource](https://docs.renovatebot.com/modules/datasource/github-releases/)

```sh
# renovate: depName=upstream/project
export PROJECT_VERSION="1.2.3"
```

```hcl
variable "PROJECT_VERSION" {
  # renovate: depName=upstream/project
  default = "1.2.3"
}
```

Use this configuration for the assignment forms shown. Replace the example paths and upstream names with the real ones. If a shell variable is assigned and exported on separate lines, keep that structure. The shell matcher accepts either form.

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "enabledManagers": ["custom.regex"],
  "dependencyDashboard": true,
  "automerge": false,
  "ignoreUnstable": true,
  "customManagers": [
    {
      "customType": "regex",
      "managerFilePatterns": ["deploy/versions.sh"],
      "datasourceTemplate": "github-releases",
      "matchStrings": [
        "# renovate: depName=(?<depName>[^\\s]+)[ \\t]*\\r?\\n[ \\t]*(?:export[ \\t]+)?[A-Za-z_][A-Za-z0-9_]*=\"(?<currentValue>[^\"\\r\\n]+)\""
      ]
    },
    {
      "customType": "regex",
      "managerFilePatterns": ["docker-bake.hcl"],
      "datasourceTemplate": "github-releases",
      "matchStrings": [
        "# renovate: depName=(?<depName>[^\\s]+)[ \\t]*\\r?\\n[ \\t]*default[ \\t]*=[ \\t]*\"(?<currentValue>[^\"\\r\\n]+)\""
      ]
    }
  ]
}
```

Use upstream tag text as published when it matches the value consumed by Compose or Bake. If an upstream publishes `v1.2.3` and both consumers expect `1.2.3`, add a package rule scoped to that upstream with `"extractVersion": "^v(?<version>.+)$"`. If the files need different formats for the same upstream, scope the extraction rule to the file that needs it. If the repository already uses Renovate for other dependencies, merge these managers into its existing configuration and preserve its manager settings. [Renovate configuration options](https://docs.renovatebot.com/configuration-options/#extractversion)

## Verification and rollout

- Validate the configuration with `renovate-config-validator` and run Renovate with `--dry-run=full` against the target repository before enabling PRs. Confirm it finds every annotated pin, skips unannotated variables, preserves the expected tag format, and proposes both file changes together for a shared dependency. [Configuration validation](https://docs.renovatebot.com/config-validation/) · [Dry runs](https://docs.renovatebot.com/self-hosted-configuration/#dryrun)
- On update PRs, syntax-check the shell script, source it in CI, resolve Compose with `docker compose config`, and inspect the resolved Bake targets with `docker buildx bake --print`. Check that the Compose images carry the expected tags and that the Bake targets receive the intended build arguments. [Compose config](https://docs.docker.com/reference/cli/docker/compose/config/) · [Bake CLI](https://docs.docker.com/reference/cli/docker/buildx/bake/)
- For the first PR, confirm each changed Compose image tag is available in its registry before merging. An upstream GitHub Release can appear before its container image is published. After merge, verify that the existing GitHub Actions workflow builds and publishes the affected Bake images.

## Assumptions

The implementation target is this checkout. GitHub Releases drive the pins that have a matching release feed. The inventory records the sources and tag formats for all other pins.

## Implementation checklist for `bryanwweber/apps-deploy`

This checkout contains both [`versions.sh`](versions.sh) and [`docker-bake.hcl`](docker-bake.hcl) at the repository root. The checklist uses this checkout as the implementation target.

### 1. Confirm the pins and their sources

- [ ] Confirm whether Mend Renovate or another Renovate installation already has access to the GitHub repository. Use the existing installation if present. Check for repository settings or shared presets before choosing which managers to enable. The checked-in [Dependabot configuration](.github/dependabot.yml) already covers GitHub Actions.
- [x] Record the authoritative release or registry source, current pin, tag format, and consumer for every candidate below. Compare at least one recent stable release with the actual image tags or build inputs before annotating a pin. Confirm any repo mapping from upstream metadata.
- [x] Select the datasource for each pin. The upstream feeds and registries below are public. The hosted installation’s access to this repository will be checked at rollout.

| File | Pin | Consumer and source to verify |
| --- | --- | --- |
| `versions.sh` | `ATUIN_VERSION` | `ghcr.io/atuinsh/atuin`. Compare GitHub release tags with the image's bare version. |
| `versions.sh` | `KARAKEEP_VERSION` | `ghcr.io/karakeep-app/karakeep`. Compare release tags with the image's bare version. |
| `versions.sh` | `KOSYNCSERVER_VERSION` | `ghcr.io/bryanwweber/kosyncserver`. Find the workflow or release feed that publishes these tags. |
| `versions.sh` | `READECK_VERSION` | `codeberg.org/readeck/readeck`. Verify the authoritative Codeberg source and matching image tag. |
| `versions.sh` | `TAILSCALE_VERSION` | `ghcr.io/tailscale/tailscale`. Preserve the leading `v` used by the image. |
| `versions.sh` | `POSTGRES_VERSION` | `postgres` in Atuin, Forgejo, and Readeck. Verify the registry tag source and keep major updates subject to explicit review of the database upgrade and rollback procedure. |
| `versions.sh` | `FORGEJO_VERSION` | `codeberg.org/forgejo/forgejo`. Verify the authoritative Codeberg source and matching image tag. |
| `docker-bake.hcl` | `CADDY_VERSION` | `caddy:<version>-builder-alpine` and `caddy:<version>-alpine`. Check that both input tags exist. |
| `docker-bake.hcl` | `CADDY_DNS_NAMECHEAP_VERSION` | `github.com/caddy-dns/namecheap`. Verify the release or tag feed. The Dockerfile supplies the leading `v` in the Go module reference. |
| `docker-bake.hcl` | `CALIBRE_VERSION` | `download.calibre-ebook.com`. Verify the release feed and the bare-version tarball URLs used by the Dockerfile for both build architectures. |
| `docker-bake.hcl` | `UBUNTU_VERSION` | Docker Hub `ubuntu`. Verify the registry tag source and the `resolute-YYYYMMDD.N` format before selecting a datasource and versioning rule. |

#### Verified pin inventory

| Pin | Current value | Renovate source and verification |
| --- | --- | --- |
| Atuin | `18.22.0` | [GitHub Releases](https://github.com/atuinsh/atuin/releases). Release `v18.26.0` corresponds to the GHCR tag `18.26.0`. |
| Karakeep | `0.31.0` | Manually managed. Its Compose configuration is retained in the opt-in `karakeep` profile. Production deployment leaves that profile disabled. |
| KOSync Server | `1.2.1` | GHCR. The [publishing workflow](https://github.com/bryanwweber/kosyncserver/blob/v1.2.1/.github/workflows/build.yml) publishes from `v*` Git tags. GHCR has a bare `1.2.1` image for `linux/amd64`. Only bare three-component tags are eligible. |
| Readeck | `0.23.4` | [Codeberg Releases](https://codeberg.org/readeck/readeck/releases). The bare release and registry tags both use `0.23.6`. |
| Tailscale | `v1.104.7` | [GitHub Releases](https://github.com/tailscale/tailscale/releases). Both the release and the GHCR image use `v1.106.4`. Stable tags retain the prefix. |
| PostgreSQL | `18.3` | [Docker Hub](https://hub.docker.com/_/postgres). Bare `18.3` and `18.4` tags exist. Renovate proposes only bare `major.minor` tags. Approve a major update on the Dependency Dashboard only after reviewing database upgrade and rollback procedures for Atuin, Forgejo, and Readeck. |
| Forgejo | `15.0.12` | [Codeberg Releases](https://codeberg.org/forgejo/forgejo/releases). Release `v17.0.2` corresponds to the Codeberg registry tag `17.0.2`. |
| Caddy | `2.11.9` | [GitHub Releases](https://github.com/caddyserver/caddy/releases). Release `v2.11.9` corresponds to both `2.11.9-builder-alpine` and `2.11.9-alpine` on Docker Hub. Both tags include AMD64 and ARM64. |
| Namecheap module | `1.0.0` | [GitHub Tags](https://github.com/caddy-dns/namecheap/tags). The [Go module proxy](https://proxy.golang.org/github.com/caddy-dns/namecheap/@v/v1.0.0.info) resolves `v1.0.0`. The Caddy Dockerfile adds the prefix. |
| Calibre | `9.19.0` | [GitHub Releases](https://github.com/kovidgoyal/calibre/releases). Release `v9.20.0` has bare-version tarball URLs for [AMD64](https://download.calibre-ebook.com/9.20.0/calibre-9.20.0-x86_64.txz) and [ARM64](https://download.calibre-ebook.com/9.20.0/calibre-9.20.0-arm64.txz). |
| Ubuntu | `resolute-20261105.1` | [Docker Hub](https://hub.docker.com/_/ubuntu). The current tag exists for AMD64 and ARM64. The feed also publishes `resolute-20261123`, so the numeric revision is optional. Renovate stays on Resolute and orders tags by date, then revision. |

### 2. Configure Renovate

- [x] Add root-level `renovate.json` with `enabledManagers: ["custom.regex"]`, the Dependency Dashboard, stable updates, and automerge disabled. Dependabot continues to manage GitHub Actions.
- [x] Scope both managers to the root filenames. The shell matcher stops at whitespace or an inline comment. The HCL matcher captures annotated, quoted defaults. [Renovate regex manager](https://docs.renovatebot.com/modules/manager/regex/)
- [x] Annotate every selected literal. Caddy and Calibre use the Bake defaults that `versions.sh` already exports to Compose. Each dependency has one stored pin.
- [x] Use `github-releases` for confirmed GitHub Releases, with package-scoped leading-`v` extraction for consumers that expect bare versions. [Renovate version extraction](https://docs.renovatebot.com/configuration-options/#extractversion)

### 3. Validate extraction and proposed updates

- [x] Run the strict validator from the root with Renovate 45.15.3. [Configuration validation](https://docs.renovatebot.com/config-validation/)
- [x] Run Renovate 45.15.3 with full dry-run and debug logging against `bryanwweber/apps-deploy`, supplying the candidate configuration and selecting `renovate-rollout` as the base branch. [Dry runs](https://docs.renovatebot.com/self-hosted-configuration/#dryrun)
- [x] Compare the 10 annotated dependencies with the inventory and inspect the proposed diffs. The unannotated Karakeep pin is outside Renovate's scope. Renovate changed only version values, kept the Tailscale `v`, and waited for Dashboard approval before proposing PostgreSQL 19.
- [x] Verify in a disposable checkout that changing the Caddy and Calibre defaults updates both the Bake target and the resolved Compose image through `versions.sh`.

### 4. Check version updates in pull requests

- [x] Add a PR validation job for changes to `versions.sh`, `docker-bake.hcl`, and the relevant Compose files. It sets up Buildx and checks for Docker, Compose, and `jq` on the runner.
- [x] Syntax-check and source `versions.sh`. Validate Compose with the Karakeep profile and dummy values, compare base and PR image lists, and check each service's resolved image. Verified locally with changes to a shared shell pin and both Bake targets. [Compose config](https://docs.docker.com/reference/cli/docker/compose/config/)
- [x] Check the Bake command exit status directly and verify both targets' arguments and versioned tags against their default pins and resolved Compose images. [Bake CLI](https://docs.docker.com/reference/cli/docker/buildx/bake/)
- [ ] Verify that Bake update PRs run the existing [Caddy](.github/workflows/build-caddy.yaml) and [Calibre](.github/workflows/build-calibre.yaml) workflows as applicable and build the changed targets without publishing. If an update PR changes both version files, verify deployment waits for all new images: a push changing `versions.sh` can trigger [direct deployment](.github/workflows/deploy.yaml) while the Bake workflows are still publishing.

A push to `main` now runs both image workflows before invoking Compose deployment. Each image workflow checks for the exact versioned tag before deciding whether to publish. Compose pulls all enabled services' images before stopping them. PR image builds skip registry login and publication.

### 5. Enable and verify the first live updates

- [ ] Merge the validated configuration and annotations, then enable the chosen Renovate installation for the repository. Confirm the Dependency Dashboard appears and the first update PR targets `main`, proposes only the intended version changes, and requires human review.
- [ ] Before merging the first Compose update, inspect every changed external image with `docker buildx imagetools inspect <image>:<tag>` and verify the deployment architecture is available. If a release appears before the corresponding image, wait for the tag to be published. For a Bake update, verify the external build inputs and the PR build. The locally built Compose image is published by the post-merge workflow.
- [ ] Observe one shell-pin update and one Bake-pin update through merge. Verify the shell update triggers the existing deploy workflow. For the Bake update, verify the build publishes the exact versioned tag to GHCR for both configured platforms, and then check that deployment completes with the expected image.
