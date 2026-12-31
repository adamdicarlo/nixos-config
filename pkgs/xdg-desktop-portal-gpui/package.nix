# xdg-desktop-portal-gpui, repackaged from the upstream release binary at
# https://github.com/M0Rf30/xdg-desktop-portal-gpui/releases.
#
# Used only for its GlobalShortcuts portal on sway: it adds `bindsym` binds at
# run time over sway's IPC. Those binds exec this binary's own path
# (`--activate ...`), so it is patched with autoPatchelf and runtime RPATH
# entries rather than wrapped in a shell script.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  libgcc,
  libGL,
  libxkbcommon,
  pipewire,
  vulkan-loader,
  wayland,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "xdg-desktop-portal-gpui";
  version = "0.8.0";

  src = fetchurl {
    url = "https://github.com/M0Rf30/xdg-desktop-portal-gpui/releases/download/${finalAttrs.version}/xdg-desktop-portal-gpui-${finalAttrs.version}-x86_64-unknown-linux-gnu.tar.gz";
    hash = "sha256-XoiDKP24diNGUVKGbpmbtkqs8eiUtpolRPkAPgfu59g=";
  };

  nativeBuildInputs = [autoPatchelfHook];

  buildInputs = [
    libgcc
    libxkbcommon
    pipewire
  ];

  # dlopen()ed by GPUI's Wayland/wgpu platform code.
  runtimeDependencies = [
    libGL
    vulkan-loader
    wayland
  ];

  installPhase = ''
    runHook preInstall

    exe=$out/lib/xdg-desktop-portal-gpui
    install -Dm0755 xdg-desktop-portal-gpui $exe
    install -Dm0644 data/gpui.portal \
      $out/share/xdg-desktop-portal/portals/gpui.portal
    install -Dm0644 data/org.freedesktop.impl.portal.desktop.gpui.service \
      $out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.gpui.service
    install -Dm0644 data/xdg-desktop-portal-gpui.service \
      $out/lib/systemd/user/xdg-desktop-portal-gpui.service
    install -Dm0644 data/config.toml \
      $out/share/doc/xdg-desktop-portal-gpui/config.toml

    substituteInPlace $out/share/dbus-1/services/*.service \
      --replace-fail /usr/lib/xdg-desktop-portal-gpui $exe
    substituteInPlace $out/lib/systemd/user/*.service \
      --replace-fail /usr/lib/xdg-desktop-portal-gpui $exe

    runHook postInstall
  '';

  meta = {
    description = "xdg-desktop-portal backend built on GPUI";
    homepage = "https://github.com/M0Rf30/xdg-desktop-portal-gpui";
    license = with lib.licenses; [mit asl20];
    platforms = ["x86_64-linux"];
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    mainProgram = "xdg-desktop-portal-gpui";
  };
})
