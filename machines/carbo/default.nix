{
  pkgs,
  inputs,
  ...
}: {
  imports = [
    ../common.nix
    ../modules/local-cache.nix
    ../laptop.nix
    ./disko.nix
    ./hardware.nix
    inputs.nixos-hardware.nixosModules.lenovo-thinkpad-x1-7th-gen
  ];

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = pkgs.lib.mkForce 8;
  };
  boot.loader.efi.canTouchEfiVariables = true;

  environment.systemPackages = with pkgs; [
    nextcloud-client
    signal-desktop
  ];

  networking.hostName = "carbo";

  system.stateVersion = "23.11"; # Did you read the comment?
}
