{inputs, ...}: [
  (final: prev: {
    amp-desktop = final.callPackage ../pkgs/amp-desktop/package.nix {};
    lurker = final.callPackage ../pkgs/lurker/package.nix {};
    lurker-previews = final.callPackage ../pkgs/lurker-previews/package.nix {};
    linear-desktop = final.callPackage ../pkgs/linear-desktop/package.nix {electron = final.electron_44;};
    xdg-desktop-portal-gpui = final.callPackage ../pkgs/xdg-desktop-portal-gpui/package.nix {};
  })

  (final: prev: let
    version = "1128dbdaf85584a519f0ee7a4d06df892cd5e849";
  in {
    splix = prev.splix.overrideAttrs (old: {
      pname = "splix-gitlab";
      inherit version;
      src = prev.fetchzip {
        url = "https://gitlab.com/adamdicarlo/splix/-/archive/patches/splix-patches.tar.bz2?path=splix";
        hash = "sha256-Mi6cHbEOe1TyIdn8aoEV2EKEwXWRN9txbOOJlc2Z67c=";
        stripRoot = true;
      };
      postPatch = prev.lib.replaceStrings ["mv -v *.ppd ppd/"] ["cd splix"] old.postPatch;
    });
  })
]
