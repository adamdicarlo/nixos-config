_: {
  services.adguardhome = let
    httpHost = "127.0.0.1";
    httpPort = 5300;
  in {
    enable = true;
    openFirewall = true;
    host = httpHost;
    port = httpPort;
    settings = {
      dns = {
        bind_hosts = ["0.0.0.0" "::1"];
      };
      http = {
        address = "${httpHost}:${builtins.toString httpPort}";
      };
      # NOTE: This replaces any custom filtering rules set in the web UI.
      user_rules = [
        # Split-horizon DNS: on the LAN, sleeping-panda.net and all its
        # subdomains go to opti (Traefik) instead of the public IP.
        "||sleeping-panda.net^$dnsrewrite=10.0.0.5"
      ];
    };
  };

  networking.firewall.allowedTCPPorts = [53];
  networking.firewall.allowedUDPPorts = [53];
}
