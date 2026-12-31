# Lurker IRC client/bouncer (replaces thelounge). Package: ../../pkgs/lurker.
#
# Everything (SQLite DB, session secret, VAPID keys, temp files) lives in
# /var/lib/lurker. Users, networks and uploaders are configured in the web UI;
# the first account created becomes the admin.
#
# Image uploads go to the public B2 bucket via Lurker's S3 driver, configured
# in Admin → Uploaders:
#   endpoint         https://s3.us-west-000.backblazeb2.com
#   region           us-west-000
#   bucket           sleeping-panda
#   access key/secret  a B2 application key with write access to the bucket
#   public base URL  https://f000.backblazeb2.com/file/sleeping-panda
#   key prefix       lurker
{
  lib,
  pkgs,
  ...
}: let
  port = 8015;
  origin = "https://lurker.sleeping-panda.net";
in {
  users.users.lurker = {
    isSystemUser = true;
    group = "lurker";
    home = "/var/lib/lurker";
  };
  users.groups.lurker = {};

  systemd.services.lurker = {
    description = "Lurker IRC client and bouncer";
    wantedBy = ["multi-user.target"];
    wants = ["network-online.target"];
    after = ["network-online.target"];

    environment = {
      NODE_ENV = "production";
      HOST = "127.0.0.1";
      PORT = toString port;
      DATABASE_PATH = "/var/lib/lurker/lurker.db";
      PUBLIC_BASE_URL = origin;

      # Behind traefik, which terminates TLS and sets X-Forwarded-For.
      COOKIE_SECURE = "true";
      LURKER_TRUST_PROXY = "true";

      WEBAUTHN_RP_ID = "lurker.sleeping-panda.net";
      WEBAUTHN_RP_NAME = "Lurker";
      WEBAUTHN_ORIGIN = origin;

      VAPID_SUBJECT = "mailto:contact@sleeping-panda.net";
    };

    serviceConfig = {
      ExecStart = lib.getExe pkgs.lurker;
      User = "lurker";
      Group = "lurker";
      StateDirectory = "lurker";
      StateDirectoryMode = "0750";
      WorkingDirectory = "/var/lib/lurker";
      Restart = "on-failure";
      RestartSec = 10;

      # Hardening. No MemoryDenyWriteExecute: V8's JIT needs W+X pages.
      CapabilityBoundingSet = "";
      LockPersonality = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      PrivateTmp = true;
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectSystem = "strict";
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      SystemCallArchitectures = "native";
      UMask = "0027";
    };
  };
}
