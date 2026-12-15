# Docker volume backups to rsync.net

The root [Docker Compose configuration](../docker-compose.yml) includes the backup service. Every day at 03:00 UTC, [docker-volume-backup](https://offen.github.io/docker-volume-backup/) archives application data and databases under `/backup/<volume-name>`. The labeled services stop while the archive is created and restart before rsync uploads it over SSH. Calibre's bind-mounted library and Tailscale's machine identity volumes are outside this backup.

## Configure 1Password

1. In the `App Deployment` vault, create a `Rsync.net Backup` Note-type item with text fields named `hostname`, `username`, `known_hosts`, and `path`. Use `de3541.rsync.net` as the hostname and a dedicated destination such as `backups/apps-deploy`, relative to the account's home.
2. Create or import a dedicated RSA-4096 client key in the same vault as an SSH Key item named `Rsync.net Backup SSH Key`. Use a key without a passphrase for unattended uploads. Add the public key to the rsync.net account's `.ssh/authorized_keys`. The GitHub `deploy` environment's existing `OP_SERVICE_ACCOUNT_TOKEN` needs read access to both items. See the [1Password SSH key docs](https://www.1password.dev/cli/ssh-keys) and the [rsync.net public key setup](https://www.rsync.net/resources/howto/ssh_keys.html).
3. Create the destination directory using your existing rsync.net login and the verified host key in [`backup/known_hosts`](known_hosts).

   ```bash
   ssh your-account@de3541.rsync.net mkdir -p backups/apps-deploy
   ```

4. Run **Deploy apps via Tailscale SSH** in GitHub Actions. GitHub Actions uses `op run` to resolve the account settings and private key from the root [deployment template](../.env.tpl). Compose copies the private key into the backup container as a secret file. The container uses that file and the image's host pin for scheduled runs. After rotating the private key in 1Password, run the workflow again. If rsync.net rotates its host key, compare the new key's fingerprint with the [published fingerprints](https://www.rsync.net/resources/fingerprints.txt) before updating the value in 1Password and redeploying.

## Ebook Manager

The existing schedule and rsync.net settings cover the Ebook Manager collection. The backup mounts only `library` and `state` from `ebook_manager_data`. The archive contains book files, sidecars, series metadata and `state/jobs.sqlite` together. The stop label pauses Ebook Manager during archive creation and gives it its four-minute shutdown grace. The inbox, activation, release ZIP, Syncthing and Tailscale identities, staged sources and temporary fulfillment files stay outside the archive.

1. Inspect the first archive under `backup/ebook_manager_data/` for `library/books/`, series metadata if present, and `state/jobs.sqlite` with any SQLite companion files. Check that there are no staged sources, temporary files or other volume subdirectories. Confirm from the backup and application logs that Ebook Manager stopped and resumed.
2. Extract the matching `library` and `state` directories into a fresh test volume, preserving numeric ownership. Use UID/GID `10001` for both directories and mode `0700` for `state`. Create an empty test `inbox` and an `acsm-tool` directory alongside them. Keep the production data volume attached to the production service.
3. Use the pinned image's Python runtime on the test volume to run `PRAGMA integrity_check` against `state/jobs.sqlite`. Inspect staged or incomplete jobs before starting a worker against that copy. In an isolated instance, browse the catalog and download a known book. Compare it with the original file.
4. For a real recovery, reprovision the ZIP and activation as described in the [Ebook Manager runbook](../ebook-manager/README.md). Repopulate the inbox through Syncthing and review any incomplete jobs whose staging was excluded before resuming intake.
