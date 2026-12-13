# Nightly unattended upgrade from GitHub, always using the latest commit of
# the stable branch this flake is on (derived from the locked nixpkgs, so
# bumping flake.nix to the next release carries over automatically).
#
# Anything pushed to main under router/ is live on roddy by the next morning.
{lib, ...}: {
  system.autoUpgrade = {
    enable = true;
    flake = "github:adamdicarlo/nixos-config?dir=router";
    flags = [
      "--override-input"
      "nixpkgs"
      "github:NixOS/nixpkgs/nixos-${lib.trivial.release}"
      "--refresh"
      "-L"
    ];
    # Only meaningful for channel-based installs; warns with flakes.
    upgrade = false;
    dates = "Wed, 04:30";
    randomizedDelaySec = "30min";
    persistent = true;
    # Reboots only when the kernel/initrd/systemd changed, and only in this
    # window.
    allowReboot = true;
    rebootWindow = {
      lower = "03:00";
      upper = "05:30";
    };
  };
}
