# WireGuard client for the home VPN on roddy (see ../../router/wireguard.nix).
#
# Usage: imports = [(import ../modules/roddy-vpn.nix {address = "10.0.1.N";})];
#
# The private key is generated on the machine itself and never leaves it:
#   sudo install -d -m 700 /etc/wireguard
#   sudo sh -c 'umask 077; wg genkey > /etc/wireguard/roddy.key'
#   sudo wg pubkey < /etc/wireguard/roddy.key   # add this as a peer on roddy
#
# Bring it up when away from home:
#   sudo systemctl start wg-quick-roddy   (stop to disconnect)
{address}: {pkgs, ...}: {
  networking.wg-quick.interfaces.roddy = {
    autostart = false;
    address = ["${address}/32"];
    dns = ["10.0.1.1"];
    privateKeyFile = "/etc/wireguard/roddy.key";
    peers = [
      {
        publicKey = "WxB879VPFG70kRf34Ucgrwz4y10dYtXQ60zNZdIDPgM=";
        endpoint = "vpn.sleeping-panda.net:51820";
        # Split tunnel: home LAN + VPN subnet only.
        allowedIPs = ["10.0.0.0/24" "10.0.1.0/24"];
        persistentKeepalive = 25;
      }
    ];
  };

  environment.systemPackages = [pkgs.wireguard-tools];
}
