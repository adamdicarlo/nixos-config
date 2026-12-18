# nftables ruleset. Nothing on the internet can reach the LAN except through
# WireGuard (see ./wireguard.nix); the router itself only exposes the WireGuard
# port (and ping) on the WAN.
{config, ...}: let
  wgPort = toString config.systemd.network.netdevs."50-wg0".wireguardConfig.ListenPort;
  # Devices allowed on the LAN but blocked from the internet (OpenWRT's
  # "local_only" rule).
  localOnlyMacs = [
    "30:cd:a7:8c:de:50" # SEC30CDA78CDE50 (10.0.0.130)
    "e8:68:e7:f4:10:4e" # desk-light-left
    "0c:b8:15:c2:76:68" # wled-desk-right
    "68:54:fd:e9:3f:10" # unnamed (10.0.0.173)
  ];
in {
  networking.firewall.enable = false;
  networking.nat.enable = false;

  networking.nftables = {
    enable = true;
    ruleset = ''
      table inet filter {
        set local_only {
          type ether_addr
          elements = { ${builtins.concatStringsSep ", " localOnlyMacs} }
        }

        chain input {
          type filter hook input priority filter; policy drop;

          ct state vmap { established : accept, related : accept, invalid : drop }
          iifname "lo" accept
          iifname { "br-lan", "wg0" } accept

          iifname "pppoe-wan" udp dport ${wgPort} accept
          iifname "pppoe-wan" icmp type echo-request limit rate 10/second accept
        }

        chain forward {
          type filter hook forward priority filter; policy drop;

          ct state vmap { established : accept, related : accept, invalid : drop }

          iifname "br-lan" oifname "pppoe-wan" ether saddr @local_only reject with icmpx admin-prohibited
          iifname "br-lan" oifname { "pppoe-wan", "wg0" } accept
          # Keep VPN clients off oddsy's Nix cache: pulling through our upload
          # is slower than going to cache.nixos.org directly. A reset makes
          # Nix give up on it instantly.
          iifname "wg0" ip daddr 10.0.0.2 tcp dport 8501 reject with tcp reset
          iifname "wg0" oifname { "br-lan", "pppoe-wan" } accept
        }

        chain output {
          type filter hook output priority filter; policy accept;
        }

        # Clamp TCP MSS to the PPPoE path MTU.
        chain mangle_forward {
          type filter hook forward priority mangle; policy accept;
          oifname "pppoe-wan" tcp flags syn / syn,rst tcp option maxseg size set rt mtu
        }
      }

      table ip nat {
        chain postrouting {
          type nat hook postrouting priority srcnat; policy accept;
          oifname "pppoe-wan" masquerade
        }
      }
    '';
  };
}
