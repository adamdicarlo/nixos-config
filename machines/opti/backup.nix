# Backups for opti.
#
# - restic -> B2 (daily): everything opti needs to rebuild its services,
#   including the Nextcloud data directory. Nextcloud goes into maintenance
#   mode for the duration so the DB dump and data files match.
# - restic -> /mnt/slab/backups/opti (daily): only the state that lives on
#   the NVMe root disk (/var/lib, Docker volumes). The slab-resident data is
#   covered on-site by the ZFS snapshots below.
# - sanoid: ZFS snapshots of slab/services and slab/backups. The backups
#   snapshots also protect echo's on-site repo (see ./restic-server.nix)
#   against deletion from echo.
#
# Wrappers for manual use: `sudo restic-b2 snapshots`, `sudo restic-local ...`.
{
  config,
  lib,
  pkgs,
  ...
}: let
  b2Endpoint = "s3.us-west-000.backblazeb2.com";

  docker = lib.getExe pkgs.docker;
  occ = "${docker} exec -u www-data nextcloud-aio-nextcloud php /var/www/html/occ";
  dumpDir = "/var/backup/nextcloud";

  # pg_dump is transactionally consistent on its own; no need to stop the DB.
  dumpNextcloudDb = ''
    ${docker} exec nextcloud-aio-database sh -c \
      'PGPASSWORD="$POSTGRES_PASSWORD" pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB"' \
      > ${dumpDir}/nextcloud.sql.tmp
    mv ${dumpDir}/nextcloud.sql.tmp ${dumpDir}/nextcloud.sql
  '';

  # Lurker's DB is in WAL mode, so copying the files could catch it mid-write.
  # sqlite's online backup is consistent without stopping Lurker.
  lurkerDumpDir = "/var/backup/lurker";
  dumpLurkerDb = ''
    ${lib.getExe pkgs.sqlite} -readonly /var/lib/lurker/lurker.db \
      ".backup ${lurkerDumpDir}/lurker.db.tmp"
    mv ${lurkerDumpDir}/lurker.db.tmp ${lurkerDumpDir}/lurker.db
  '';

  # State on the NVMe root disk.
  rootDiskPaths = [
    "/srv/nextcloud"
    # AIO's own config, including the passphrase and generated passwords.
    "/var/lib/docker/volumes/nextcloud_aio_mastercontainer"
    # /var/www/html: config.php (instanceid, passwordsalt, secret) and apps.
    "/var/lib/docker/volumes/nextcloud_aio_nextcloud"
    dumpDir
    lurkerDumpDir
    "/var/lib/acme"
    "/var/lib/bazarr"
    "/var/lib/jellyseerr"
    "/var/lib/private/AdGuardHome"
    "/var/lib/sabnzbd"
    "/var/lib/lurker"
    # Retired; kept until its history is imported into Lurker.
    "/var/lib/thelounge"
    "/var/lib/traefik"
  ];

  # Regenerable data. Redis, Apache, Elasticsearch, and the raw Postgres
  # volumes are left out by not being listed at all.
  exclude = [
    "/mnt/slab/services/jellyfin/log"
    "/mnt/slab/services/jellyfin/metadata"
    "/mnt/slab/services/*/logs"
    "/mnt/slab/services/*/MediaCover"
    "/mnt/slab/services/nextcloud/appdata_*/preview"
    "/var/lib/thelounge/storage"
    # Covered by lurkerDumpDir instead.
    "/var/lib/lurker/lurker.db*"
    "/var/lib/lurker/tmp"
  ];

  common = {
    initialize = true;
    passwordFile = config.age.secrets.restic_opti_password.path;
    inherit exclude;
    extraBackupArgs = ["--exclude-caches"];
    runCheck = true;
  };
in {
  age.secrets.restic_opti_password.file = ../../secrets/restic_opti_password.age;
  age.secrets.restic_opti_b2_env.file = ../../secrets/restic_opti_b2_env.age;

  systemd.tmpfiles.rules = [
    "d ${dumpDir} 0700 root root - -"
    "d ${lurkerDumpDir} 0700 root root - -"
  ];

  services.restic.backups = {
    b2 =
      common
      // {
        repository = "s3:https://${b2Endpoint}/opti-server-backup";
        environmentFile = config.age.secrets.restic_opti_b2_env.path;
        paths = ["/mnt/slab/services"] ++ rootDiskPaths;
        backupPrepareCommand = ''
          #!${pkgs.runtimeShell}
          set -euo pipefail
          ${occ} maintenance:mode --on
          ${dumpNextcloudDb}
          ${dumpLurkerDb}
        '';
        # Runs as ExecStopPost, so also after a failed backup.
        backupCleanupCommand = "${occ} maintenance:mode --off";
        pruneOpts = ["--keep-daily 7" "--keep-weekly 5" "--keep-monthly 12"];
        checkOpts = ["--read-data-subset=1%"];
        timerConfig = {
          OnCalendar = "01:30";
          Persistent = true;
          RandomizedDelaySec = "10m";
        };
      };

    local =
      common
      // {
        repository = "/mnt/slab/backups/opti";
        paths = rootDiskPaths;
        backupPrepareCommand = ''
          #!${pkgs.runtimeShell}
          set -euo pipefail
          ${dumpNextcloudDb}
          ${dumpLurkerDb}
        '';
        pruneOpts = ["--keep-daily 14" "--keep-weekly 8" "--keep-monthly 12"];
        checkOpts = ["--read-data-subset=5%"];
        timerConfig = {
          OnCalendar = "00:30";
          Persistent = true;
        };
      };
  };

  services.sanoid = {
    enable = true;
    datasets = {
      "slab/services" = {
        autosnap = true;
        autoprune = true;
        hourly = 24;
        daily = 14;
        monthly = 3;
      };
      "slab/backups" = {
        autosnap = true;
        autoprune = true;
        hourly = 0;
        daily = 14;
        monthly = 3;
      };
    };
  };
}
