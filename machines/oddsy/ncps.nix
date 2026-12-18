# ncps: LAN pull-through cache for cache.nixos.org and the cachix caches the
# flake uses. Clients use it via ../modules/local-cache.nix.
#
# The signing key is pinned (not auto-generated) so clients can trust a fixed
# public key, which is in local-cache.nix. To rotate it:
#   nix key generate-secret --key-name oddsy.lan-1 > key  # then agenix -e
#   nix key convert-secret-to-public < key                # update local-cache.nix
{config, ...}: let
  port = 8501;
in {
  age.secrets.ncps-signing-key.file = ../../secrets/ncps_signing_key.age;

  services.ncps = {
    enable = true;
    server.addr = ":${toString port}";
    cache = {
      hostName = "oddsy.lan";
      secretKeyPath = config.age.secrets.ncps-signing-key.path;
      maxSize = "100G";
      # Evict least-recently-used paths down to maxSize.
      lru.schedule = "0 4 * * *";
      upstream = {
        urls = [
          "https://cache.nixos.org"
          "https://nix-community.cachix.org"
          "https://fufexan.cachix.org"
        ];
        publicKeys = [
          "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
          "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
          "fufexan.cachix.org-1:LwCDjCJNJQf5XD2BV+yamQIMZfcKWR9ISIFy5curUsY="
        ];
      };
    };
  };

  # LAN only in practice: roddy rejects VPN clients on this port
  # (see ../../router/firewall.nix), so they go straight to upstream.
  networking.firewall.allowedTCPPorts = [port];
}
