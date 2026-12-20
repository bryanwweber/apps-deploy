# Ebook Manager

Point your OPDS reader at <https://ebook.apps.bryanwweber.com/opds>.
Caddy forwards this hostname to `ebook-manager:8080`. Syncthing writes to
`/data/inbox`, which Ebook Manager reads every five seconds. Only Ebook
Manager receives the activation secrets and mounts the library.

## Before deployment

1. Make sure the deployment host can pull both images pinned in
   [versions.sh](../versions.sh). Create `ebook-library` and `ebook-inbox` using
   the [host setup instructions](../README.md#setting-up-a-new-host).
2. For **new, empty volumes only**, run this once against the deployment
   Docker context. Both services use UID and GID 10001 for inbox files.

   ```sh
   docker run --rm -v ebook-library:/library -v ebook-inbox:/inbox alpine sh -ec '
       for dir in /library /inbox; do
         test -z "$(ls -A "$dir")" || { echo "$dir is not empty" >&2; exit 1; }
       done
       chown 10001:10001 /library /inbox
       chmod 700 /library /inbox
     '
   ```

   For existing volumes, check permissions before starting.
3. Give the deployment service account read access to the `Ebook Manager`
   item in the `App Deployment` vault. The [deployment template](../.env.tpl)
   references `activation.xml`, `device.xml` and `devicesalt`. Store the two XML
   files unchanged. Set `devicesalt` to the single-line Base64 encoding of the
   original binary file. Compose mounts that text as `/data/activation/devicesalt.b64`.
   Redeploy after rotating the files.
4. Add `tag:ebook-manager` to the tailnet with owners `autogroup:owner` and
   `tag:apps-deploy`. Allow `tag:caddy` to reach TCP 8080 and trusted sending
   devices to reach TCP 22000 on that tag. The catalog has no login, so only
   trusted readers should have access through Caddy.

## Set up the Syncthing listener

After deployment, run these commands from the repository root using the
deployment Docker context and Compose environment. The Syncthing GUI and
API listen on loopback inside the shared network namespace. Use the CLI
inside the container to administer the listener.

```sh
ebook_syncthing() {
  docker compose exec -T --user 10001:10001 syncthing syncthing "$@"
}
```

Run this once to use direct TCP connections over Tailscale, disable discovery,
relays and port mapping, and create the receive-only folder.

```sh
ebook_syncthing cli - <<'EOF'
config options raw-listen-addresses 0 set tcp://0.0.0.0:22000
config options global-ann-enabled set false
config options local-ann-enabled set false
config options relays-enabled set false
config options natenabled set false
config folders add --id ebook-inbox --path /data/inbox --type receiveonly
EOF
```

## Pair a device

1. Connect the sending device to Tailscale. Run `ebook_syncthing device-id`
   on the server side. On the sending device, choose **Add Remote Device**
   and paste that ID. Under **Advanced → Addresses**, replace `dynamic`
   with `tcp://ebook-manager:22000`. Use the sidecar's Tailscale IP if
   MagicDNS is unavailable. Save the device.
2. On the sender, open **Actions → Show ID**. Copy its ID into the following
   commands to register the sender and share the inbox with it.

   ```sh
   peer_id='PASTE-SENDER-DEVICE-ID-HERE'
   ebook_syncthing cli config devices add --device-id "$peer_id"
   ebook_syncthing cli config folders ebook-inbox devices add --device-id "$peer_id"
   ```

3. Accept the folder offer on the sender. Keep folder ID `ebook-inbox`,
   choose a dedicated local folder and set **Folder Type** to **Send Only**.
   Pair only devices you trust with the entire inbox. Syncthing also
   propagates deletions from the sender.
4. Save `test.txt` in the sender's folder. Once Syncthing reports **Up to
   Date**, check for a connected TCP peer and confirm the file arrived.

   ```sh
   ebook_syncthing cli show connections
   docker compose exec -T syncthing cat /data/inbox/test.txt
   ```

Repeat the pairing steps for each additional sender. The `ebook-syncthing`
volume stores the device identity, settings and pairings. Keep it when
recreating the containers. If the identity is lost, set up the listener
again and pair its new device ID with each sender.
