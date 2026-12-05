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

Upstream GitHub Releases are the source of truth for the Compose and Bake version pins. The target repository is separate from this workspace, so the paths, assignment syntax, upstream project names, and tag formats in the example need to be checked against that repository during implementation.

## Implementation checklist for `bryanwweber/apps-deploy`

This checkout contains both [`versions.sh`](versions.sh) and [`docker-bake.hcl`](docker-bake.hcl) at the repository root. The checklist uses this checkout as the implementation target.

### 1. Confirm the pins and their sources

- [ ] Confirm whether Mend Renovate or another Renovate installation already has access to the GitHub repository. Use the existing installation if present. Check for repository settings or shared presets before choosing which managers to enable. The checked-in [Dependabot configuration](.github/dependabot.yml) already covers GitHub Actions.
- [ ] Record the authoritative release or registry source, current pin, tag format, and consumer for every candidate below. Compare at least one recent stable release with the actual image tags or build inputs before annotating a pin. Confirm any repo mapping from upstream metadata.
- [ ] Decide which pins have usable GitHub Releases. For each exception, explicitly record whether it will stay manually managed or use a separately scoped datasource. Verify registry or release access with the Renovate identity when credentials are required.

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

### 2. Configure Renovate

- [ ] Add root-level `renovate.json` or extend the existing configuration. For a new installation, start with `enabledManagers: ["custom.regex"]`, the Dependency Dashboard, stable updates, and human review. If Renovate already covers other files, add the custom managers to its current setup and scope the new update policy to the version pins as needed.
- [ ] Scope the shell and HCL managers to the two root filenames with anchored file patterns. Adapt the supplied shell regex to capture the existing unquoted `export NAME=value` lines, stopping at whitespace or an inline comment. Keep the HCL regex scoped to annotated, quoted `default` assignments. Make the bot replace only the version value. [Renovate regex manager](https://docs.renovatebot.com/modules/manager/regex/)
- [ ] Add an annotation immediately above every selected literal in its source file. Caddy and Calibre pins live in Bake. The loop at the top of `versions.sh` already exports their resolved arguments for Compose, so annotate those defaults in Bake. Give two independently stored pins the same dependency identity only when they track the same upstream release.
- [ ] Set `github-releases` for confirmed GitHub Release sources. Apply leading-`v` extraction only where the consumer expects a bare version. Match the upstream package and, when consumers differ, the file using `matchFileNames`. Verify each selected versioning rule on stable releases and prereleases. [Renovate version extraction](https://docs.renovatebot.com/configuration-options/#extractversion) · [File matching](https://docs.renovatebot.com/configuration-options/#matchfilenames)

### 3. Validate extraction and proposed updates

- [ ] From the repository root, run `npx --yes --package renovate -- renovate-config-validator --strict` and fix all validation errors or migration warnings. Use the Renovate version selected for rollout when running the validator and dry run. [Configuration validation](https://docs.renovatebot.com/config-validation/)
- [ ] Run Renovate with `--dry-run=full` and debug logging before enabling hosted PRs. Ensure the dry run reads the candidate annotations and candidate config. Use an isolated test repository with the candidate files on its default branch, or explicitly supply the candidate configuration and select the candidate branch for a dry run of the target repository. Confirm the repository, branch, and configuration in the logs. [Dry runs](https://docs.renovatebot.com/self-hosted-configuration/#dryrun) · [Base branch configuration](https://docs.renovatebot.com/configuration-options/#usebasebranchconfig)
- [ ] Compare the extracted filenames, dependency names, datasources, and current values with the inventory. Verify that unannotated pins are skipped and that a proposed update preserves formatting and the expected tag text. If production pins are already current, use an older known-good pin in the isolated test to exercise the proposed change.
- [ ] If the final inventory has a release tracked in both files, verify the dry run puts both edits in one PR. For the existing Bake-backed Compose pins, verify that changing a Bake default updates both the Bake target and the resolved Compose image through `versions.sh`.

### 4. Check version updates in pull requests

- [ ] Add a PR validation job for changes to `versions.sh`, `docker-bake.hcl`, and the relevant Compose files. Set up Bash, Docker Compose, Buildx, and `jq`, and confirm the runner has Docker at `/usr/bin/docker`, the path used by the script.
- [ ] In the same Bash step, run `bash -n versions.sh`, source `./versions.sh`, and assert the expected Bake and shell variables are populated. Run `docker compose --profile karakeep config --quiet` followed by `docker compose --profile karakeep config --images`, using dummy values for required environment variables and paths. Compare before and after image lists and confirm the expected tags for every affected service, including services sharing a pin. [Compose config](https://docs.docker.com/reference/cli/docker/compose/config/)
- [ ] Run `docker buildx bake --progress quiet --file docker-bake.hcl --print caddy calibre`. Assert both targets' relevant `.args` and versioned `.tags` match their pins, and check that the versioned Caddy and Calibre tags agree with the resolved Compose images. Check the Bake command exit status directly so that a failure inside the shell script's process substitution cannot pass validation. [Bake CLI](https://docs.docker.com/reference/cli/docker/buildx/bake/)
- [ ] Verify that Bake update PRs run the existing [Caddy](.github/workflows/build-caddy.yaml) and [Calibre](.github/workflows/build-calibre.yaml) workflows as applicable and build the changed targets without publishing. If an update PR changes both version files, verify deployment waits for all new images: a push changing `versions.sh` can trigger [direct deployment](.github/workflows/deploy.yaml) while the Bake workflows are still publishing.

### 5. Enable and verify the first live updates

- [ ] Merge the validated configuration and annotations, then enable the chosen Renovate installation for the repository. Confirm the Dependency Dashboard appears and the first update PR targets `main`, proposes only the intended version changes, and requires human review.
- [ ] Before merging the first Compose update, inspect every changed external image with `docker buildx imagetools inspect <image>:<tag>` and verify the deployment architecture is available. If a release appears before the corresponding image, wait for the tag to be published. For a Bake update, verify the external build inputs and the PR build. The locally built Compose image is published by the post-merge workflow.
- [ ] Observe one shell-pin update and one Bake-pin update through merge. Verify the shell update triggers the existing deploy workflow. For the Bake update, verify the build publishes the exact versioned tag to GHCR for both configured platforms, and then check that deployment completes with the expected image.
