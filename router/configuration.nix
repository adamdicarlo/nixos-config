{
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [
    ./hardware.nix
    ./disko.nix
    ./network.nix
    ./firewall.nix
    ./dns-dhcp.nix
    ./wireguard.nix
    ./ddns.nix
    ./auto-upgrade.nix
  ];

  networking.hostName = "roddy";
  time.timeZone = "America/Los_Angeles";
  i18n.defaultLocale = "en_US.UTF-8";

  nix = {
    channel.enable = false;
    settings = {
      experimental-features = ["nix-command" "flakes"];
      trusted-users = ["root" "@wheel"];
      warn-dirty = false;
    };
    registry.nixpkgs.flake = inputs.nixpkgs;
    nixPath = ["nixpkgs=${inputs.nixpkgs.outPath}"];
    gc = {
      automatic = true;
      dates = "weekly";
      persistent = true;
      options = "--delete-older-than 30d";
    };
    optimise.automatic = true;
  };

  services.openssh = {
    enable = true;
    # Reachability is governed by ./firewall.nix (LAN + VPN only).
    openFirewall = false;
    # ed25519 only. This also limits agenix's identityPaths (derived from
    # hostKeys) to this key.
    hostKeys = [
      {
        path = "/etc/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Set a password with `passwd` after install. It's needed for sudo and for
  # logging in on the serial console if the network is down.
  users.users.adam = {
    isNormalUser = true;
    description = "Adam DiCarlo";
    extraGroups = ["wheel"];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHw1DBIi3+PCiDnWkPohhHFVKqnAcKzUUezulxxywGHa adam@bikko.org"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEbs7eDyOmFy3rZV4zCI6Pz+5srASislwVs36/XcM4sq adam@bikko.org"
    ];
    uid = 1000;
  };

  services.irqbalance.enable = true;
  services.fstrim.enable = true;

  environment.systemPackages = with pkgs; [
    btop
    conntrack-tools
    dnsutils
    ethtool
    git
    iperf3
    mtr
    neovim
    nftables
    ppp
    tcpdump
    wireguard-tools
    inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  documentation.enable = lib.mkDefault false;

  system.stateVersion = "26.11";
}
