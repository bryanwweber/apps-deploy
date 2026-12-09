# Docker volume backups to rsync.net

The root [Docker Compose configuration](../docker-compose.yml) includes the backup service. Every day at 03:00 UTC, [docker-volume-backup](https://offen.github.io/docker-volume-backup/) archives the ten application data and database volumes under `/backup/<volume-name>`. The labeled services stop while the archive is created and restart before rsync uploads it over SSH. Calibre's bind-mounted library and Tailscale's machine identity volumes are outside this backup.

Each run uploads a timestamped archive. Archives accumulate in the destination until removed. To change the schedule or enable age encryption before upload, add the corresponding fields to the 1Password item and uncomment their references in [the deployment template](../.env.tpl). Keep the matching decryption identity available for restores. See the [upstream encryption documentation](https://offen.github.io/docker-volume-backup/how-tos/encrypt-backups.html).

## Configure 1Password and GitHub

1. In the `App Deployment` vault, create a `Rsync.net Backup` item with text fields named `hostname`, `username`, and `path`. Use the account's assigned rsync.net hostname and a dedicated destination such as `backups/apps-deploy`, relative to the account's home.
2. Create or import a dedicated Ed25519 key in the same vault as an SSH Key item named `Rsync.net Backup SSH Key`. Add its public key to the rsync.net account's `.ssh/authorized_keys`. The unattended job needs a key usable without a passphrase. The GitHub `deploy` environment's existing `OP_SERVICE_ACCOUNT_TOKEN` needs read access to both items. See the [1Password SSH key docs](https://www.1password.dev/cli/ssh-keys) and the [rsync.net public key setup](https://www.rsync.net/resources/howto/ssh_keys.html).
3. Get the server's Ed25519 host key using the exact hostname from 1Password. Compare the resulting fingerprint with the [rsync.net published fingerprints](https://www.rsync.net/resources/fingerprints.txt). Save the full verified `known_hosts` line, including the hostname, as the `RSYNC_NET_KNOWN_HOSTS` secret in the GitHub `deploy` environment.

   ```bash
   ssh-keyscan -t ed25519 your-server.rsync.net
   ```

   Check the fingerprint by piping the result into `ssh-keygen -lf -`.

4. Create the destination directory using your existing rsync.net login and the verified host key.

   ```bash
   ssh your-account@your-server.rsync.net mkdir -p backups/apps-deploy
   ```

5. Run **Deploy apps via Tailscale SSH** in GitHub Actions. The backup build job publishes the versioned image to GitHub Container Registry. The deployment job pulls that image, stops the backup scheduler before taking down the app containers, and starts the full Compose project. Create the external volumes during host setup, including the Karakeep volumes when its profile is off.

GitHub Actions resolves the account settings through 1Password and passes the private key and host pin into the backup container as Compose secret files. The container uses these files for scheduled runs. After rotating the key or updating the host pin, run the workflow again.

Renovate tracks the upstream Docker image tag in [Docker Bake](../docker-bake.hcl). To rebuild after changing the image files while keeping the same upstream version, run the deploy workflow with `rebuild` set to `backup`.

## Verify the first backup

With Docker access to the deployment host, find the backup container and list the destination to check SSH authentication and host verification. Trigger the first backup when the labeled services can be paused.

```bash
backup_container=$(docker ps -q \
  --filter label=com.docker.compose.project=apps-deploy \
  --filter label=com.docker.compose.service=backup)
docker exec "$backup_container" sh -c '
  rsync --list-only -e "ssh -F /etc/ssh/rsync-net.conf" \
    "${RSYNC_NET_USER}@${RSYNC_NET_HOST}:${RSYNC_NET_PATH%/}/"
'
docker exec "$backup_container" /usr/bin/backup
docker logs --tail=100 "$backup_container"
```

Repeat the listing to confirm a new archive appears. For a restore check, download it with rsync or SFTP, decrypt it with the matching age identity if applicable, and run `tar -tzf <archive>` to inspect the volume directories. To test recovering a volume, extract its directory into a fresh Docker volume while preserving numeric ownership. See the [upstream restore procedure](https://offen.github.io/docker-volume-backup/how-tos/restore-volumes-from-backup.html).
