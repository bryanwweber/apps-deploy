# Docker volume backups to rsync.net

The backup project runs on the same Docker host as the apps. Every day at 03:00 UTC, [docker-volume-backup](https://offen.github.io/docker-volume-backup/) archives the ten application data and database volumes under `/backup/<volume-name>`. The labeled services stop while the archive is created and restart before rsync uploads it over SSH. Schedule the job outside app deployments. Calibre's bind-mounted library and Tailscale's machine identity volumes are outside this backup.

Each run uploads a timestamped archive. Archives accumulate in the destination until removed. Set `BACKUP_AGE_PUBLIC_KEYS` in `.env` to encrypt archives before upload using an age recipient. Keep the matching decryption identity available for restores. See the [upstream encryption documentation](https://offen.github.io/docker-volume-backup/how-tos/encrypt-backups.html).

## Set up

1. From the repository root, copy `backup/.env.example` to `backup/.env` and enter your rsync.net account hostname, username, and a dedicated path. The example path is relative to the account's home.
2. Create or import a dedicated Ed25519 key in the `App Deployment` vault as an SSH Key item named `Rsync.net Backup SSH Key`. Add its public key to the rsync.net account's `.ssh/authorized_keys`. For a different vault or item, set `RSYNC_NET_SSH_KEY_REF` to its full 1Password secret reference with the `?ssh-format=openssh` suffix. An unattended job needs a key usable without a passphrase. See the [1Password SSH key docs](https://www.1password.dev/cli/ssh-keys) and the [rsync.net public key setup](https://www.rsync.net/resources/howto/ssh_keys.html).
3. Save the rsync.net server's Ed25519 host key in `backup/known_hosts`. Use the exact hostname from `backup/.env`, and compare the fingerprint printed by `ssh-keygen` with the [rsync.net published fingerprints](https://www.rsync.net/resources/fingerprints.txt) before accepting the file.

   ```bash
   ssh-keyscan -t ed25519 your-server.rsync.net > backup/known_hosts
   ssh-keygen -lf backup/known_hosts
   ```

4. Create the destination with your existing rsync.net login. Substitute the account and path from `backup/.env`.

   ```bash
   ssh -o UserKnownHostsFile=backup/known_hosts -o GlobalKnownHostsFile=/dev/null \
     -o StrictHostKeyChecking=yes \
     your-account@your-server.rsync.net mkdir -p backups/apps-deploy
   ```

5. Deploy the updated app Compose files using the [normal app deployment](../README.md#setting-up-a-new-host). This applies the stop labels to the existing app containers. The backup project expects all ten volumes to be present on that Docker host, including the precreated Karakeep volumes when the Karakeep profile is off.
6. Select the same Docker context or set the same `DOCKER_HOST` you use for the app stack. Sign in to `op` using your 1Password account or a service account with read access to the vault, then run this from the repository root with Docker Compose and Buildx installed.

   ```bash
   bash backup/deploy.sh
   ```

   The script builds the image and uses Compose to copy the key and host pins into the container as files. The key stays out of the image and container environment. The running container can use its copy without a 1Password session. Rerun the script after rotating the key or changing the host pins.

## Verify the first backup

Run from the `backup` directory with the same Docker context. List the destination to check SSH authentication and host verification before triggering a backup, which stops the labeled services while archiving.

```bash
docker compose exec -T backup sh -c '
  rsync --list-only -e "ssh -F /etc/ssh/rsync-net.conf" \
    "${RSYNC_NET_USER}@${RSYNC_NET_HOST}:${RSYNC_NET_PATH%/}/"
'
docker compose exec -T backup /usr/bin/backup
docker compose logs --tail=100 backup
```

Repeat the listing to confirm a new archive appears. For a restore check, download it with rsync or SFTP, decrypt it with the matching age identity if applicable, and run `tar -tzf <archive>` to inspect the volume directories. To test recovering a volume, extract its directory into a fresh Docker volume while preserving numeric ownership. See the [upstream restore procedure](https://offen.github.io/docker-volume-backup/how-tos/restore-volumes-from-backup.html).
