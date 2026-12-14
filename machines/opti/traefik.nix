{config, ...}: {
  users.users.traefik.extraGroups = ["acme"];

  services.traefik = let
    certDir = config.security.acme.certs."sleeping-panda.net".directory;

    routerServerPairs = [
      (simple "adguardhome" "http://10.0.0.1:3000/")
      (simple "bazarr" "http://localhost:6767/")
      (simple "hass" "http://10.0.0.3:8123/")
      (simple "jellyfin" "http://localhost:8096/")
      (simple "jellyseerr" "http://localhost:5055/")
      (simple "radarr" "http://localhost:7878/")
      (simple "sabnzbd" "http://localhost:8080/")
      (simple "sonarr" "http://localhost:8989/")
      (simple "thelounge" "http://localhost:9000/")
      {
        router = {
          rule = "Host(`nextcloud-aio.sleeping-panda.net`)";
          entryPoints = "websecure";
          middlewares = ["nextcloud-chain"];
          service = "nextcloud-aio";
          tls = true;
        };
        # The AIO mastercontainer only serves its interface over HTTPS (container
        # port 8080, published as 8192), with a self-signed certificate.
        serverUrl = "https://localhost:8192/";
        serversTransport = "insecure-skip-verify";
      }
      {
        router = {
          rule = "Host(`nextcloud.sleeping-panda.net`)";
          entryPoints = "websecure";
          middlewares = ["nextcloud-chain"];
          service = "nextcloud";
          tls = true;
        };
        serverUrl = "http://localhost:11000/";
      }
      {
        router = {
          rule = "Host(`restic.sleeping-panda.net`)";
          entryPoints = "websecure";
          middlewares = ["lan-only"];
          service = "restic";
          tls = true;
        };
        serverUrl = "http://127.0.0.1:8100/";
      }
      {
        router = {
          rule = "Host(`traefik.sleeping-panda.net`)";
          entryPoints = "websecure";
          service = "api@internal";
          tls = true;
        };
        serverUrl = null;
      }
    ];

    simple = service: url: {
      router = {
        inherit service;
        entryPoints = "websecure";
        rule = "Host(`${service}.sleeping-panda.net`)";
        tls = true;
      };
      serverUrl = url;
    };

    routers =
      builtins.map (service: service.router) routerServerPairs;

    services =
      builtins.listToAttrs
      (
        builtins.map (
          service: {
            name = service.router.service;
            value = {
              loadBalancer =
                {servers = [{url = service.serverUrl;}];}
                // (
                  if service ? serversTransport
                  then {inherit (service) serversTransport;}
                  else {}
                );
            };
          }
        )
        (
          builtins.filter
          (service: service.serverUrl != null)
          routerServerPairs
        )
      );

    middlewares = {
      # Home LAN and WireGuard VPN (roddy doesn't NAT VPN traffic).
      lan-only = {
        ipAllowList.sourceRange = ["10.0.0.0/24" "10.0.1.0/24"];
      };
      nextcloud-secure-headers = {
        headers = {
          hostsProxyHeaders = [
            "X-Forwarded-Host"
          ];
          referrerPolicy = "same-origin";
        };
      };
      https-redirect = {
        redirectscheme = {
          scheme = "https";
        };
      };
      nextcloud-chain = {
        chain = {
          middlewares = [
            "https-redirect"
            "nextcloud-secure-headers"
          ];
        };
      };
    };
  in {
    enable = true;
    dynamicConfigOptions = {
      http = {
        inherit middlewares routers services;
        serversTransports.insecure-skip-verify.insecureSkipVerify = true;
      };
      tls = {
        certificates = [
          {
            certFile = "${certDir}/cert.pem";
            keyFile = "${certDir}/key.pem";
            stores = ["default"];
          }
        ];
      };
    };
    staticConfigOptions = {
      api.dashboard = true;
      dns = ["localhost"];
      entryPoints = {
        web = {
          address = ":80";
          http.redirections.entryPoint = {
            to = "websecure";
            scheme = "https";
            permanent = true;
          };
        };
        websecure = {
          address = ":443";
          # Traefik's 60s default can cut off a restic pack upload over a
          # slow VPN link.
          transport.respondingTimeouts.readTimeout = "10m";
        };
      };
      global = {
        checkNewVersion = false;
        sendAnonymousUsage = false;
      };
    };
  };

  networking.firewall.allowedTCPPorts = [80 443];
}
