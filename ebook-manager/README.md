# Ebook Manager on Hetzner

Add `https://ebooks.apps.bryanwweber.com/opds/index.xml` as an OPDS catalog in KOReader. Anyone who can reach the existing Caddy endpoint can browse the full catalog and download books without a separate login. Protected books still require a reader authorized to open the original files. The Calibre catalog remains at its existing address.

## Before approving the first deployment

1. Publish `ghcr.io/bryanwweber/ebook-manager:v1.0.0` and confirm the Hetzner Docker context can pull it with the deployment's registry access. The bundled receiver uses `ghcr.io/syncthing/syncthing:2.2.0`.
2. Check the host for an existing Syncthing receiver. The deploy workflow enables the `ebook-sync` Compose profile by default. If an existing receiver can serve the inbox, set the `deploy` environment variable `APPS_DEPLOY_PROFILES` to `external-ebook-sync` to leave the bundled receiver disabled. Give the existing receiver only the `inbox` subdirectory of `ebook_manager_data`. If it runs as a different user, use a shared group and configure new files to be readable by UID `10001`. Use that receiver's hostname and inbox mount path in the pairing steps below.
3. Create the tailnet tags `tag:ebook-manager` and, for the bundled receiver, `tag:ebook-sync`. Allow the deployment's Tailscale key to enroll them. Grant `tag:caddy` access to `tag:ebook-manager` on TCP `8080`, the phone access to the receiver on TCP `22000`, and only the administrator access to its GUI on TCP `8384`. Check existing grants for broader access to those ports. Make `ebooks.apps.bryanwweber.com` resolve to the existing Caddy endpoint using the same DNS setup as Calibre.
4. Provision the volumes and enroll the fulfillment account using the steps below. Check long-form volume subpaths with the Compose client and Docker Engine used for deployment. Approve the existing GitHub `deploy` job once setup is complete.

### Provision the volumes

Run these commands from the operator's machine using the existing Hetzner Docker context. Set `context` to the actual name of that context.

```bash
context=hetzner-host
d() { docker --context "$context" "$@"; }

d volume create ebook_manager_data
d volume create ebook_manager_activation
d run --rm \
  --mount type=volume,source=ebook_manager_data,target=/data \
  --mount type=volume,source=ebook_manager_activation,target=/activation \
  busybox:1.37 sh -ec '
    mkdir -p /data/inbox /data/library /data/state /data/acsm-tool
    chown 10001:10001 /data/inbox /data/library /data/state /activation
    chmod 0700 /data/inbox /data/library /data/state /activation
    chmod 0755 /data/acsm-tool
  '
d run --rm --user 10001:10001 \
  --mount type=volume,source=ebook_manager_data,target=/inbox,volume-subpath=inbox,readonly \
  busybox:1.37 ls /inbox
```

The bundled Syncthing receiver runs as UID/GID `10001` and has write access to the inbox. Ebook Manager mounts the same subdirectory read-only. The app writes to `library` and `state`. Syncthing's configuration and pairing identity persist in `ebook_syncthing_config`, and each sidecar keeps its own Tailscale identity volume.

Download the complete `ACSM_Input_v0.1.1.zip` release and perform interactive ByteBooks registration in a separate extracted copy. Follow the app's [enrollment instructions](https://github.com/bryanwweber/ebook-manager#acsm-enrollment) and use the account already authorized for the intended reader. Keep the ZIP and activation files in local paths outside the repository. Set `release_zip` and `activation_dir` to those paths and copy the files into the remote volumes.

```bash
d run --rm -i \
  --mount type=volume,source=ebook_manager_data,target=/tool,volume-subpath=acsm-tool \
  --workdir /tool busybox:1.37 sh -ec '
    cat > .release.zip
    echo "69c1beb8f6072e9dac1dc191b9177ce7c664705b71a5e009a8f1c14cf19b6283  .release.zip" \
      | sha256sum -c
    chmod 0644 .release.zip
    mv .release.zip ACSM_Input_v0.1.1.zip
  ' < "$release_zip"

for file in activation.xml device.xml devicesalt; do
  d run --rm -i --user 10001:10001 \
    --mount type=volume,source=ebook_manager_activation,target=/activation \
    --workdir /activation busybox:1.37 sh -ec '
      umask 077
      cat > "$1.new"
      test -s "$1.new"
      mv "$1.new" "$1"
    ' sh "$file" < "$activation_dir/$file" || break
done
```

## Pair the phone and verify the pilot

1. Open the bundled receiver's GUI at `http://ebook-sync:8384` from the administrator's tailnet device. Set a GUI username and password and store them outside the repo. Set the sync listen address to `tcp://0.0.0.0:22000`. Disable global discovery, local discovery, relaying and NAT traversal on the dedicated receiver.
2. Exchange Device IDs with the phone. In the phone's receiver settings use `tcp://ebook-sync:22000` as the static address. Choose an Android directory that both the download flow and Syncthing can access. Share it as **Send Only** with folder ID `libby-acsm-inbox`. Accept it on the receiver as **Receive Only** at `/inbox`. Record the Android folder path and receiver Device ID for re-pairing.
3. Save a Libby ACSM in that Android directory. Use a distinct filename for a second loan if Android suggests the same name. Confirm the worker records one committed job, KOReader shows one catalog entry, and the download opens with the existing authorization. The worker leaves the synced ACSM in place. An Android deletion can propagate to the server inbox, and the committed library copy remains available.
4. Deliver the same ACSM again and recreate Ebook Manager. Confirm the catalog still shows one entry and the same acquisition URL works. Check that a normal tailnet reader can open the feed and download endpoint through Caddy and that direct access to TCP `8080` and the sync GUI is limited to their configured tailnet grants.

Use the app's [operator commands](https://github.com/bryanwweber/ebook-manager#operation) to inspect jobs. See the [backup runbook](../backup/README.md#ebook-manager) for an archive and restore check.

## Roll back

For a proxy-only rollback, use the previous published Caddy image and recreate `caddy`. Its image tag is recorded by the previous deployment. To roll the app back, pin the last compatible published Ebook Manager image in `versions.sh` and use the approved deployment workflow. For a first-pilot rollback, revert the integration commit and approve the deployment. Keep the external `ebook_manager_data` and `ebook_manager_activation` volumes and the receiver's identity volumes for recovery.
