# Backups of /home/adam to two independent restic repos:
#
# - opti (on-site, every 2 hours) via the REST server in
#   ../opti/restic-server.nix, reachable on the LAN or VPN.
# - B2 (off-site, daily).
#
# Neither depends on the other, so a broken repo on one side doesn't spread to
# the other, and off-site backups keep running while away from home.
#
# Wrappers for manual use: `restic-opti snapshots`, `restic-b2 snapshots`
# (as adam).
{
  config,
  lib,
  pkgs,
  ...
}: let
  b2Endpoint = "s3.us-west-000.backblazeb2.com";

  home = "/home/adam";

  exclude = [
    # Nextcloud client folder; its data is backed up on opti.
    "${home}/Sync"
    "${home}/Local"

    # Caches and trash
    "${home}/.bun/install/cache"
    "${home}/.cache"
    "${home}/.cargo"
    "${home}/.config/Claude/claude-code"
    "${home}/.config/Slack/Cache"
    "${home}/.elm"
    "${home}/.lamdera"
    "${home}/.local/share/Trash"
    "${home}/.local/share/claude"
    "${home}/.local/share/mise"
    "${home}/.local/share/pipx"
    "${home}/.local/share/pnpm"
    "${home}/.mozilla/firefox/*/storage"
    "${home}/.nix-portable"
    "${home}/.npm"
    "${home}/.zen/*/storage"
    "${home}/.zoom"
    "${home}/go/pkg/mod"

    # Games, Wine/Proton prefixes, and downloadable models
    "${home}/Games"
    "${home}/.lmstudio/models"
    "${home}/.local/share/Steam"
    "${home}/.local/share/claude"
    "${home}/.local/share/doomseeker"
    "${home}/.local/share/flatpak"
    "${home}/.local/share/umu"
    "${home}/.wine"
    "${home}/.wine32"

    # Container storage (also partly owned by subuids adam can't read)
    "${home}/.local/share/containers"

    # Build output and dependency directories anywhere
    "node_modules"
    ".direnv"

    # Disk images
    "*.img"
    "*.iso"
    "*.qcow2"
    "*.raw"
    "*.vdi"
    "*.vhd"
    "*.vhdx"
    "*.vmdk"
  ];

  # restic can't filter on "extension AND size", so list large videos before
  # each run. Glob metacharacters in names are escaped, since restic treats
  # each line as a pattern.
  videoExcludes = name: let
    out = "/run/restic-backups-${name}/video-excludes";
  in {
    backupPrepareCommand = ''
      ${lib.getExe pkgs.findutils} ${home} -xdev \
        -path ${home}/Sync -prune -o \
        -type f \( -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.mov' \
          -o -iname '*.webm' -o -iname '*.avi' -o -iname '*.m4v' \) \
        -size +200M -print \
        | ${lib.getExe pkgs.gnused} 's/[][*?\\]/\\&/g' > ${out}
    '';
    extraBackupArgs = ["--exclude-caches" "--exclude-file=${out}"];
  };

  common = name:
    {
      user = "adam";
      initialize = true;
      inhibitsSleep = true;
      passwordFile = config.age.secrets.restic_echo_password.path;
      paths = [home];
      inherit exclude;
      runCheck = true;
    }
    // videoExcludes name;

  adamSecret = file: {
    inherit file;
    owner = "adam";
  };
in {
  age.secrets = {
    restic_echo_password = adamSecret ../../secrets/restic_echo_password.age;
    restic_echo_b2_env = adamSecret ../../secrets/restic_echo_b2_env.age;
    restic_echo_rest_env = adamSecret ../../secrets/restic_echo_rest_env.age;
  };

  services.restic.backups = {
    opti =
      common "opti"
      // {
        repository = "rest:https://restic.sleeping-panda.net/echo/";
        environmentFile = config.age.secrets.restic_echo_rest_env.path;
        pruneOpts = ["--keep-hourly 24" "--keep-daily 14" "--keep-weekly 8" "--keep-monthly 12"];
        checkOpts = ["--read-data-subset=2%"];
        timerConfig = {
          OnCalendar = "00/2:15";
          Persistent = true;
        };
      };

    b2 =
      common "b2"
      // {
        repository = "s3:https://${b2Endpoint}/echo-laptop-backup";
        environmentFile = config.age.secrets.restic_echo_b2_env.path;
        pruneOpts = ["--keep-daily 7" "--keep-weekly 4" "--keep-monthly 6"];
        checkOpts = ["--read-data-subset=1%"];
        # Midday, when the laptop is likely awake. Persistent catches up on
        # missed runs after boot or resume.
        timerConfig = {
          OnCalendar = "12:45";
          Persistent = true;
          RandomizedDelaySec = "30m";
        };
      };
  };

  # Skip runs on battery; the timer fires again later.
  systemd.services.restic-backups-opti.unitConfig.ConditionACPower = true;
  systemd.services.restic-backups-b2.unitConfig.ConditionACPower = true;

  # inhibitsSleep runs `systemd-inhibit --what=sleep --mode=block` as adam.
  # polkit only allows that without a prompt from an active login session,
  # and a system service has none, so allow it explicitly.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.login1.inhibit-block-sleep" &&
          subject.user == "adam") {
        return polkit.Result.YES;
      }
    });
  '';
}
