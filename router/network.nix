# Interfaces. Physical ports, left to right as seen from the back:
#   wan0 (00:0d:b9:5e:9f:9c) -> ONT, PPPoE on VLAN 201 (CenturyLink)
#   lan0 (00:0d:b9:5e:9f:9d) -> main switch
#   lan1 (00:0d:b9:5e:9f:9e) -> spare LAN port
# lan0 and lan1 are bridged into br-lan (10.0.0.1/24). IPv4 only for now.
{
  config,
  lib,
  ...
}: let
  lanAddress = "10.0.0.1";
in {
  networking = {
    useNetworkd = true;
    useDHCP = false;
    # The router resolves through its own AdGuard Home; fall back to public
    # resolvers if it's down (glibc moves on when 127.0.0.1 refuses).
    nameservers = ["127.0.0.1" "9.9.9.9" "1.1.1.1"];
    search = ["lan"];
  };
  services.resolved.enable = false;

  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
    "net.ipv4.conf.all.rp_filter" = 1;
    "net.ipv4.conf.default.rp_filter" = 1;
    "net.ipv6.conf.all.forwarding" = 0;
  };

  systemd.network = {
    enable = true;
    wait-online.anyInterface = true;

    links = {
      "10-wan0" = {
        matchConfig.PermanentMACAddress = "00:0d:b9:5e:9f:9c";
        linkConfig.Name = "wan0";
      };
      "10-lan0" = {
        matchConfig.PermanentMACAddress = "00:0d:b9:5e:9f:9d";
        linkConfig.Name = "lan0";
      };
      "10-lan1" = {
        matchConfig.PermanentMACAddress = "00:0d:b9:5e:9f:9e";
        linkConfig.Name = "lan1";
      };
    };

    netdevs = {
      "20-wan201" = {
        netdevConfig = {
          Kind = "vlan";
          Name = "wan201";
        };
        vlanConfig.Id = 201;
      };
      "20-br-lan" = {
        netdevConfig = {
          Kind = "bridge";
          Name = "br-lan";
        };
      };
    };

    networks = {
      "30-wan0" = {
        matchConfig.Name = "wan0";
        vlan = ["wan201"];
        networkConfig = {
          LinkLocalAddressing = "no";
          IPv6AcceptRA = false;
        };
        linkConfig.RequiredForOnline = "carrier";
      };
      # PPPoE discovery runs on this; it carries no IP config itself.
      "30-wan201" = {
        matchConfig.Name = "wan201";
        networkConfig = {
          LinkLocalAddressing = "no";
          IPv6AcceptRA = false;
        };
        linkConfig.RequiredForOnline = "carrier";
      };
      "30-lan-ports" = {
        matchConfig.Name = "lan0 lan1";
        networkConfig.Bridge = "br-lan";
        linkConfig.RequiredForOnline = "enslaved";
      };
      "40-br-lan" = {
        matchConfig.Name = "br-lan";
        address = ["${lanAddress}/24"];
        networkConfig = {
          ConfigureWithoutCarrier = true;
          IPv6AcceptRA = false;
        };
        linkConfig.RequiredForOnline = "no";
      };
      # pppoe-wan is deliberately unmanaged by networkd: pppd owns its
      # address and adds the default route on every (re)connect.
    };
  };

  # The repo is public, so both the PPPoE username and password are secrets.
  # roddy_pppoe_user.age is a pppd options file containing one line:
  #   user "<username>"
  # roddy_pppoe_secrets.age is a pap/chap-secrets file:
  #   "<username>" * "<password>" *
  age.secrets.pppoe-user.file = ../secrets/roddy_pppoe_user.age;
  age.secrets.pppoe-secrets.file = ../secrets/roddy_pppoe_secrets.age;
  environment.etc = {
    "ppp/pap-secrets".source = config.age.secrets.pppoe-secrets.path;
    "ppp/chap-secrets".source = config.age.secrets.pppoe-secrets.path;
  };

  services.pppd = {
    enable = true;
    peers.centurylink = {
      autostart = true;
      enable = true;
      config = ''
        plugin pppoe.so
        nic-wan201
        ifname pppoe-wan
        file ${config.age.secrets.pppoe-user.path}
        hide-password
        noauth
        noipdefault
        defaultroute
        mtu 1492
        mru 1492
        persist
        maxfail 0
        holdoff 5
        lcp-echo-interval 10
        lcp-echo-failure 6
      '';
    };
  };
  systemd.services."pppd-centurylink" = {
    after = ["sys-subsystem-net-devices-wan201.device"];
    bindsTo = ["sys-subsystem-net-devices-wan201.device"];
    restartTriggers = [
      config.age.secrets.pppoe-user.file
      config.age.secrets.pppoe-secrets.file
    ];
  };

  # Never let networkd remove pppd's default route.
  systemd.network.config.networkConfig.ManageForeignRoutes = lib.mkDefault false;
}
