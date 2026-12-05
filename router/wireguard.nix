# WireGuard VPN: the only way in from the internet. Clients land on
# 10.0.1.0/24 and can reach the LAN (and, for full-tunnel configs, the
# internet through the router). Use 10.0.1.1 as the client's DNS server to
# get ad blocking and split-horizon sleeping-panda.net.
#
# Endpoint for clients: vpn.sleeping-panda.net:51820 (kept current by ./ddns.nix).
#
# Adding a client:
#   wg genkey | tee client.key | wg pubkey > client.pub
# then add a peer below with the next free address, and give the client:
#   [Interface]
#   PrivateKey = <client.key>
#   Address = 10.0.1.N/32
#   DNS = 10.0.1.1
#   [Peer]
#   PublicKey = <roddy's public key: `sudo wg show wg0 public-key`>
#   Endpoint = vpn.sleeping-panda.net:51820
#   AllowedIPs = 10.0.0.0/24, 10.0.1.0/24   # split tunnel
#   # AllowedIPs = 0.0.0.0/0                # full tunnel
#   PersistentKeepalive = 25
{config, ...}: let
  peers = [
    {
      name = "iphone";
      publicKey = "mGvxSL9omgpAQzJDWtVU6OBObgaIclYvBns7Yrq3aFk=";
      ip = "10.0.1.2";
    }
    {
      # Client config: ../machines/modules/roddy-vpn.nix
      name = "echo";
      publicKey = "KLuml5dlzsX/qQXcXojpoa+vrgt2R5xbHfYoLQAF3TE=";
      ip = "10.0.1.3";
    }
  ];
in {
  age.secrets.wg-private-key = {
    file = ../secrets/roddy_wg_private_key.age;
    owner = "systemd-network";
    group = "systemd-network";
    mode = "0400";
  };

  systemd.network = {
    netdevs."50-wg0" = {
      netdevConfig = {
        Kind = "wireguard";
        Name = "wg0";
      };
      wireguardConfig = {
        PrivateKeyFile = config.age.secrets.wg-private-key.path;
        ListenPort = 51820;
      };
      wireguardPeers =
        map (p: {
          PublicKey = p.publicKey;
          AllowedIPs = ["${p.ip}/32"];
        })
        peers;
    };
    networks."50-wg0" = {
      matchConfig.Name = "wg0";
      address = ["10.0.1.1/24"];
      linkConfig.RequiredForOnline = "no";
    };
  };

  # Masquerade full-tunnel VPN traffic out the WAN is covered by the
  # `oifname "pppoe-wan" masquerade` rule in ./firewall.nix.
}
