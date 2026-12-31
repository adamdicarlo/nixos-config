# Link previews and inline media for Lurker (./lurker.nix), via lurker-previews.
#
# The decoder fetches whatever URLs people paste and parses the bytes with
# libvips and ffmpeg, so it is treated as compromisable: it must reach the
# public internet and nothing else. Upstream does this with a Docker bridge
# plus firewall rules; here it gets its own network namespace instead:
#
#   lurker (host) 10.98.0.1 ── veth ── 10.98.0.2 decoder (netns lurker-previews)
#
# - Outbound goes out enp3s0 via NAT, except to private/special ranges.
# - It can't open connections to the host (sshd, traefik, ...), only answer
#   Lurker's. Nothing else can reach it.
# - No IPv6 on the link, so no link-local path to the host.
# - systemd's IP filter blocks the same private ranges a second time.
# - DNS goes to public resolvers, not the LAN's.
#
# The decoder checks this at boot and every ten minutes: if it can connect to
# any of its probe targets, it stops serving (/health returns 503).
{
  lib,
  pkgs,
  ...
}: let
  ns = "lurker-previews";
  hostIf = "lp-host";
  nsIf = "lp-ns";
  hostAddr = "10.98.0.1";
  nsAddr = "10.98.0.2";
  port = 8030;
  externalIf = "enp3s0";

  # Never reachable from the decoder, whatever DNS says.
  privateV4 = [
    "0.0.0.0/8"
    "10.0.0.0/8"
    "100.64.0.0/10"
    "127.0.0.0/8"
    "169.254.0.0/16"
    "172.16.0.0/12"
    "192.0.0.0/24"
    "192.168.0.0/16"
    "198.18.0.0/15"
    "224.0.0.0/4"
    "240.0.0.0/4"
  ];

  ip = lib.getExe' pkgs.iproute2 "ip";
  iptables = "iptables -w";

  resolvConf = pkgs.writeText "lurker-previews-resolv.conf" ''
    nameserver 1.1.1.1
    nameserver 9.9.9.9
  '';
in {
  systemd.services."${ns}-netns" = {
    description = "Network namespace for lurker-previews";
    before = ["${ns}.service"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      set -euo pipefail
      ${ip} netns delete ${ns} 2>/dev/null || true
      ${ip} link delete ${hostIf} 2>/dev/null || true

      ${ip} netns add ${ns}
      ${ip} netns exec ${ns} ${lib.getExe' pkgs.procps "sysctl"} -qw \
        net.ipv6.conf.all.disable_ipv6=1 net.ipv6.conf.default.disable_ipv6=1
      ${ip} link add ${hostIf} type veth peer name ${nsIf} netns ${ns}
      echo 1 > /proc/sys/net/ipv6/conf/${hostIf}/disable_ipv6

      ${ip} addr add ${hostAddr}/30 dev ${hostIf}
      ${ip} link set ${hostIf} up
      ${ip} -n ${ns} link set lo up
      ${ip} -n ${ns} addr add ${nsAddr}/30 dev ${nsIf}
      ${ip} -n ${ns} link set ${nsIf} up
      ${ip} -n ${ns} route add default via ${hostAddr}
    '';
    # Deleting the namespace takes the veth pair with it.
    preStop = "${ip} netns delete ${ns}";
  };

  networking.nat = {
    enable = true;
    internalInterfaces = [hostIf];
    externalInterface = externalIf;
  };

  # Own chains, jumped to from the top of INPUT and FORWARD. Docker sets the
  # FORWARD policy to DROP, so the decoder's outbound traffic is accepted here.
  # DROP rather than REJECT, as upstream asks, so probes time out.
  networking.firewall.extraCommands = ''
    for chain in lurker-previews-in lurker-previews-fwd; do
      ${iptables} -N $chain 2>/dev/null || ${iptables} -F $chain
    done

    ${iptables} -A lurker-previews-in -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    ${iptables} -A lurker-previews-in -j DROP

    ${lib.concatMapStrings (net: ''
        ${iptables} -A lurker-previews-fwd -i ${hostIf} -d ${net} -j DROP
      '')
      privateV4}
    ${iptables} -A lurker-previews-fwd -i ${hostIf} -o ${externalIf} -j ACCEPT
    ${iptables} -A lurker-previews-fwd -i ${externalIf} -o ${hostIf} \
      -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    ${iptables} -A lurker-previews-fwd -i ${hostIf} -j DROP
    ${iptables} -A lurker-previews-fwd -o ${hostIf} -j DROP

    ${iptables} -C INPUT -i ${hostIf} -j lurker-previews-in 2>/dev/null \
      || ${iptables} -I INPUT 1 -i ${hostIf} -j lurker-previews-in
    for dir in -i -o; do
      ${iptables} -C FORWARD $dir ${hostIf} -j lurker-previews-fwd 2>/dev/null \
        || ${iptables} -I FORWARD 1 $dir ${hostIf} -j lurker-previews-fwd
    done

    ip6tables -w -C INPUT -i ${hostIf} -j DROP 2>/dev/null \
      || ip6tables -w -I INPUT 1 -i ${hostIf} -j DROP
  '';
  networking.firewall.extraStopCommands = ''
    ${iptables} -D INPUT -i ${hostIf} -j lurker-previews-in 2>/dev/null || true
    for dir in -i -o; do
      ${iptables} -D FORWARD $dir ${hostIf} -j lurker-previews-fwd 2>/dev/null || true
    done
    ip6tables -w -D INPUT -i ${hostIf} -j DROP 2>/dev/null || true
  '';

  systemd.services.${ns} = {
    description = "Lurker link-preview decoder";
    wantedBy = ["multi-user.target"];
    bindsTo = ["${ns}-netns.service"];
    after = ["${ns}-netns.service" "firewall.service"];

    environment = {
      HOST = nsAddr;
      PORT = toString port;
      # Known listeners the decoder must NOT reach: the host over the veth, the
      # host on the LAN, and the router. The default gateway (the host side of
      # the veth) on :22 and :80 is probed as well.
      LURKER_PREVIEWS_SELFTEST_TARGETS = lib.concatStringsSep "," [
        "${hostAddr}:443"
        "${hostAddr}:22"
        "10.0.0.5:22"
        "10.0.0.1:53"
      ];
      USER_AGENT_CONTACT = "https://lurker.sleeping-panda.net";
    };

    serviceConfig = {
      ExecStart = lib.getExe pkgs.lurker-previews;
      NetworkNamespacePath = "/run/netns/${ns}";
      # glibc would otherwise ask nscd on the host, which resolves via the LAN.
      BindReadOnlyPaths = ["${resolvConf}:/etc/resolv.conf"];
      InaccessiblePaths = ["/run/nscd"];
      Restart = "on-failure";
      RestartSec = 5;

      IPAddressAllow = ["${hostAddr}/32"];
      IPAddressDeny = privateV4 ++ ["fc00::/7" "fe80::/10"];

      # Upstream's container limits: 512 MiB without swap, 128 threads,
      # a small noexec /tmp for ffmpeg's scratch files.
      MemoryMax = "512M";
      MemorySwapMax = 0;
      TasksMax = 128;
      CPUQuota = "200%";
      TemporaryFileSystem = "/tmp:size=256m,mode=1777,noexec,nosuid,nodev";

      DynamicUser = true;
      CapabilityBoundingSet = "";
      LockPersonality = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      PrivateIPC = true;
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectProc = "invisible";
      ProtectSystem = "strict";
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX"];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = ["@system-service" "~@privileged"];
      UMask = "0077";
    };
  };
}
