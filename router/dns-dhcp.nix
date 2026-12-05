# DNS + DHCP.
#
# - AdGuard Home answers DNS on :53 for the LAN and VPN clients (ad blocking,
#   split-horizon for sleeping-panda.net), and forwards `.lan` names and
#   private reverse lookups to dnsmasq.
# - dnsmasq does DHCP and serves `<host>.lan` names on 127.0.0.1:5335 only.
#   It has no upstream; AdGuard Home handles everything else.
_: let
  dnsmasqAddr = "127.0.0.1:5335";

  # mac, ip, hostname (hostname optional)
  staticLeases = [
    ["d8:9e:f3:3f:de:d7" "10.0.0.5" "opti"]
    ["00:e0:4c:01:92:d1" "10.0.0.2" "oddsy"]
    ["52:54:00:a3:ca:e3" "10.0.0.3" "hass"]
    ["30:cd:a7:8c:de:50" "10.0.0.130" "SEC30CDA78CDE50"]
    ["e8:68:e7:f4:10:4e" "10.0.0.159" "desk-light-left"]
    ["0c:b8:15:c2:76:68" "10.0.0.199" "wled-desk-right"]
    ["68:54:fd:e9:3f:10" "10.0.0.173"]
  ];
in {
  services.dnsmasq = {
    enable = true;
    # The router's own resolv.conf points at AdGuard Home (see ./network.nix).
    resolveLocalQueries = false;
    settings = {
      port = 5335;
      listen-address = "127.0.0.1";
      interface = "br-lan";
      bind-dynamic = true;

      no-resolv = true;
      no-hosts = true;
      domain-needed = true;
      bogus-priv = true;
      domain = "lan";
      local = ["/lan/" "/0.0.10.in-addr.arpa/"];
      expand-hosts = true;
      # Static hosts resolve even before they renew a lease from dnsmasq.
      host-record =
        ["roddy.lan,roddy,10.0.0.1"]
        ++ map (l: "${builtins.elemAt l 2}.lan,${builtins.elemAt l 2},${builtins.elemAt l 1}")
        (builtins.filter (l: builtins.length l == 3) staticLeases);

      dhcp-authoritative = true;
      dhcp-range = "10.0.0.100,10.0.0.249,12h";
      dhcp-option = [
        "option:router,10.0.0.1"
        "option:dns-server,10.0.0.1"
        "option:domain-search,lan"
      ];
      dhcp-host = map (builtins.concatStringsSep ",") staticLeases;
    };
  };

  services.adguardhome = {
    enable = true;
    # Declared settings win on every start; anything else (filter lists,
    # clients, etc.) can still be managed in the web UI at http://10.0.0.1:3000.
    mutableSettings = true;
    settings = {
      http.address = "10.0.0.1:3000";
      dns = {
        # The firewall keeps :53 off the WAN. Binding 0.0.0.0 also covers wg0,
        # which may not exist yet when AdGuard Home starts.
        bind_hosts = ["0.0.0.0"];
        port = 53;
        upstream_dns = [
          "https://dns.quad9.net/dns-query"
          "https://cloudflare-dns.com/dns-query"
          "[/lan/]${dnsmasqAddr}"
        ];
        bootstrap_dns = ["9.9.9.9" "1.1.1.1"];
        fallback_dns = ["9.9.9.9" "1.1.1.1"];
        use_private_ptr_resolvers = true;
        local_ptr_upstreams = [dnsmasqAddr];
      };
      # NOTE: This replaces any custom filtering rules set in the web UI.
      user_rules = [
        # Split-horizon DNS: on the LAN (and VPN), sleeping-panda.net and all
        # its subdomains go to opti (Traefik) instead of the public IP.
        "||sleeping-panda.net^$dnsrewrite=10.0.0.5"
        # ...except the WireGuard endpoint, which must resolve to the public
        # IP even when a phone looks it up from home Wi-Fi.
        "@@||vpn.sleeping-panda.net^$dnsrewrite"

        # Miscellaneous overrides
        "@@||analytics.umami.is^$important"
        "@@||events.mapbox.com^$important"
        "@@||portland.pianosale.org^$important"
        "@@||umami.is^$important"
        "@@||view.observeinc.com^$important"
      ];
    };
  };

  systemd.services.adguardhome = {
    after = ["dnsmasq.service"];
    wants = ["dnsmasq.service"];
  };
}
