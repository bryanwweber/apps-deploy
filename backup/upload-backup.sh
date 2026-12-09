#!/bin/sh
set -eu

archive=${COMMAND_RUNTIME_ARCHIVE_FILEPATH:?Missing backup archive path}
destination="${RSYNC_NET_USER:?}@${RSYNC_NET_HOST:?}:${RSYNC_NET_PATH:?}"

exec rsync --times --perms --chmod=F600 --timeout=120 \
    -e 'ssh -F /etc/ssh/rsync-net.conf' -- "$archive" "${destination%/}/"
