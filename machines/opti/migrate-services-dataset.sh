#!/usr/bin/env bash
# One-time migration: move /mnt/slab/services from the root `slab` dataset
# into its own `slab/services` dataset so sanoid can snapshot it without
# snapshotting media and downloads.
#
# Usage (on opti): sudo ./migrate-services-dataset.sh
#
# 1. Creates slab/services mounted at a temporary path.
# 2. Copies everything while services are still running (slow pass).
# 3. Stops the services that write there, copies again (fast pass).
# 4. Swaps the dataset into place and starts the services again.
#
# The old data stays at /mnt/slab/services.old until you delete it.
set -euo pipefail

src=/mnt/slab/services
tmp=/mnt/slab/services.new
old=/mnt/slab/services.old
dataset=slab/services

units=(jellyfin radarr sonarr sabnzbd)

if [[ $EUID -ne 0 ]]; then
  echo "Run as root." >&2
  exit 1
fi
if zfs list "$dataset" >/dev/null 2>&1; then
  echo "$dataset already exists; nothing to do." >&2
  exit 1
fi
if [[ -e $old || -e $tmp ]]; then
  echo "$old or $tmp already exists; clean up first." >&2
  exit 1
fi

rsync_() {
  rsync -aHAX --numeric-ids --info=progress2 "$@" "$src/" "$tmp/"
}

echo "==> Space used by $src:"
du -sh "$src"
zfs list -o name,avail slab

zfs create -o mountpoint="$tmp" "$dataset"

echo "==> Pass 1 (services still running)"
rsync_

echo "==> Stopping services"
# Nextcloud AIO: the mastercontainer starts the other containers itself, so
# remember which ones are running and stop them all.
mapfile -t containers < <(docker ps --format '{{.Names}}' --filter name='^nextcloud-aio-')
if ((${#containers[@]})); then
  docker stop -t 120 "${containers[@]}"
fi
systemctl stop "${units[@]}"

restart() {
  echo "==> Starting services"
  systemctl start "${units[@]}"
  if ((${#containers[@]})); then
    # Database and Redis first, then the rest.
    docker start nextcloud-aio-database nextcloud-aio-redis 2>/dev/null || true
    docker start "${containers[@]}"
  fi
}
trap 'echo "!! Failed; restarting services on the OLD data." >&2; restart' ERR

echo "==> Pass 2 (services stopped)"
rsync_ --delete

echo "==> Swapping dataset into place"
mv "$src" "$old"
# Inherited from slab, this becomes /mnt/slab/services.
zfs inherit mountpoint "$dataset"
rmdir "$tmp" 2>/dev/null || true

trap - ERR
restart

echo
zfs list -r slab
echo
echo "Done. Check that Jellyfin, Radarr, Sonarr, SABnzbd and Nextcloud work,"
echo "then remove the old copy with:  sudo rm -rf $old"
