# Keep sleeping-panda.net pointed at our public IP (moved here from opti).
# On the LAN and VPN, AdGuard Home overrides it to 10.0.0.5 (see ./dns-dhcp.nix).
{config, ...}: {
  age.secrets.cloudflare_api_key.file = ../secrets/cloudflare_api_key.age;

  services.cloudflare-dyndns = {
    enable = true;
    apiTokenFile = config.age.secrets.cloudflare_api_key.path;
    # vpn.* is the WireGuard endpoint; it's exempt from the LAN rewrite in
    # ./dns-dhcp.nix so it always resolves to the public IP.
    domains = ["sleeping-panda.net" "vpn.sleeping-panda.net"];
    # Must be DNS-only: Cloudflare's proxy won't carry WireGuard's UDP.
    proxied = false;
    ipv6 = false;
  };
}
