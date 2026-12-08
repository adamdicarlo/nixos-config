# restic REST server: on-site backup target for other machines (echo).
#
# Reachable as https://restic.sleeping-panda.net through Traefik, from the
# LAN and the WireGuard VPN only (see the lan-only middleware in
# ./traefik.nix). Each htpasswd user can only access /<username>/.
#
# The htpasswd secret holds one bcrypt line per client:
#   htpasswd -nB echo
{config, ...}: {
  age.secrets.restic_server_htpasswd = {
    file = ../../secrets/restic_server_htpasswd.age;
    owner = "restic";
    group = "restic";
  };

  services.restic.server = {
    enable = true;
    # Lives on slab/backups, which sanoid snapshots daily (./backup.nix).
    dataDir = "/mnt/slab/backups/rest-server";
    listenAddress = "127.0.0.1:8100";
    privateRepos = true;
    htpasswd-file = config.age.secrets.restic_server_htpasswd.path;
  };
}
