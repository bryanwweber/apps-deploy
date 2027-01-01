# Docker volume backups to rsync.net

The root [Docker Compose configuration](../docker-compose.yml) includes the backup service. Every day at 03:00 UTC, [docker-volume-backup](https://offen.github.io/docker-volume-backup/) archives the application data and database volumes under `/backup/<volume-name>`. The labeled services stop while the archive is created and restart before Offen uploads it over SSH. Calibre's bind-mounted library and Tailscale's machine identity volumes are outside this backup.

Ebook Manager stops during the backup so its books, covers and SQLite catalog are archived together under `/backup/ebook-library`. The inbox, activation secrets and Syncthing state are excluded.

## Rolling retention

The [backup service](docker-compose.yml) uses [three Offen schedules](https://offen.github.io/docker-volume-backup/how-tos/define-different-retention-schedules.html). Each UTC date runs exactly one schedule at 03:00 with up to 90 seconds of jitter. A weekly or monthly archive replaces that day's daily archive.

| Schedule | Day of month | Filename prefix | Retention |
| --- | --- | --- | --- |
| Monthly | 1 | `apps-deploy-monthly-` | 93 days |
| Weekly | 8, 15, 22, 29 when present | `apps-deploy-weekly-` | 21 days |
| Daily | All other days | `apps-deploy-daily-` | 3 days |

Offen prunes by age within each prefix when that schedule runs. The target is roughly three archives per tier. Counts vary with month length, missed runs and the time until the next pruning pass. To restore a particular date, check all three prefixes.

After deployment, check the backup logs for three scheduled jobs and verify that the next upload has the expected prefix. Older archives named `apps-deploy-YYYY-MM-DDTHH-MM-SSZ.tar.gz` stay untouched. Keep them until the new schedules cover the desired history and you have tested a restore. Review those legacy files separately before removing any to reclaim space.

## Configure 1Password

1. In the `App Deployment` vault, create a `Rsync.net Backup` Note-type item with text fields named `hostname`, `username`, `known_hosts`, and `path`. Use `de3541.rsync.net` as the hostname and a dedicated destination such as `backups/apps-deploy`, relative to the account's home.
2. Create or import a dedicated RSA-4096 client key in the same vault as an SSH Key item named `Rsync.net Backup SSH Key`. Use a key without a passphrase for unattended uploads. Add the public key to the rsync.net account's `.ssh/authorized_keys`. The GitHub `deploy` environment's existing `OP_SERVICE_ACCOUNT_TOKEN` needs read access to both items. See the [1Password SSH key docs](https://www.1password.dev/cli/ssh-keys) and the [rsync.net public key setup](https://www.rsync.net/resources/howto/ssh_keys.html).
3. Create the destination directory using your existing rsync.net login and the verified host key in [`backup/known_hosts`](known_hosts).

   ```bash
   ssh your-account@de3541.rsync.net mkdir -p backups/apps-deploy
   ```

4. Run **Deploy apps via Tailscale SSH** in GitHub Actions. GitHub Actions uses `op run` to resolve the account settings and private key from the root [deployment template](../.env.tpl). Compose copies the private key into the backup container as a secret file. The container uses that file and the image's host pin for scheduled runs. After rotating the private key in 1Password, run the workflow again. If rsync.net rotates its host key, compare the new key's fingerprint with the [published fingerprints](https://www.rsync.net/resources/fingerprints.txt) before updating the value in 1Password and redeploying.
