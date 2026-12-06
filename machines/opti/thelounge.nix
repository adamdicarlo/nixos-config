{
  config,
  lib,
  pkgs,
  ...
}: let
  # Uploads are published to this public B2 bucket so people outside the VPN
  # can see them; thelounge itself stays private.
  bucket = "sleeping-panda";
  publicBaseUrl = "https://f000.backblazeb2.com/file/${bucket}/";

  # Called by the patched uploader as `<hook> <local path> <key>`, where key is
  # `<random hex>/<original filename>`, matching the URL thelounge hands out.
  # B2 credentials come from RCLONE_B2_ACCOUNT / RCLONE_B2_KEY in the env file.
  publishUpload = pkgs.writeShellApplication {
    name = "thelounge-publish-upload";
    runtimeInputs = [pkgs.rclone];
    text = ''
      exec rclone --config /dev/null copyto --no-check-dest "$1" ":b2:${bucket}/$2"
    '';
  };
in {
  age.secrets.thelounge_b2_env.file = ../../secrets/thelounge_b2_env.age;

  services.thelounge = {
    enable = true;
    port = 9000;

    package = pkgs.thelounge.overrideAttrs (old: {
      patches = (old.patches or []) ++ [./thelounge-upload-hook.patch];
    });

    extraConfig = {
      host = "127.0.0.1";
      reverseProxy = true;
      prefetch = true;
      prefetchStorage = true;
      prefetchMaxImageSize = 16384;

      fileUpload = {
        enable = true;
        baseUrl = publicBaseUrl;
      };
    };
  };

  systemd.services.thelounge = {
    environment.THELOUNGE_UPLOAD_HOOK = lib.getExe publishUpload;
    serviceConfig.EnvironmentFile = config.age.secrets.thelounge_b2_env.path;
  };
}
