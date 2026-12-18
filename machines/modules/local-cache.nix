# Use the LAN binary cache on oddsy (see ../oddsy/ncps.nix) ahead of the
# public caches. Off the LAN, oddsy.lan doesn't resolve (and roddy rejects
# VPN clients on the port), so Nix skips it and uses the public caches.
_: {
  nix.settings = {
    # extra-* so the default cache.nixos.org entries are kept as fallback.
    # priority=10 beats cache.nixos.org (40) and cachix (41).
    extra-substituters = ["http://oddsy.lan:8501?priority=10"];
    extra-trusted-public-keys = ["oddsy.lan-1:kOdDSbvgCeZ1WUxNKrsiSkhFu9LGyshPIyKFoSj5QeE="];
    # Fail fast if oddsy is down instead of stalling every build.
    connect-timeout = 5;
  };
}
