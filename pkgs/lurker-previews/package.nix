# lurker-previews, Lurker's link-preview decoder:
# https://github.com/amiantos/lurker-previews
#
# Fetches pasted links and decodes their images and video posters, so the main
# Lurker process never parses untrusted bytes. Like Lurker, it runs straight
# from TypeScript under tsx. ffmpeg (for video posters) is put on its PATH.
{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs_24,
  ffmpeg-headless,
}:
buildNpmPackage (finalAttrs: {
  pname = "lurker-previews";
  version = "0.2.3";

  src = fetchFromGitHub {
    owner = "amiantos";
    repo = "lurker-previews";
    tag = "v${finalAttrs.version}";
    hash = "sha256-5P4h+axFmaELx+t+X6MNkzuSxxBg6HDGnfG0fTKetmY=";
  };

  nodejs = nodejs_24;
  npmDepsHash = "sha256-Gn/NQbVUwQF50Wl1MqfcSEIIK+T0Zvvomrm/N2lkaaE=";

  nativeBuildInputs = [makeWrapper];

  dontNpmBuild = true;

  installPhase = ''
    runHook preInstall

    npm prune --omit=dev --no-save $npmFlags

    app=$out/lib/lurker-previews
    mkdir -p $app $out/bin
    cp -r package.json package-lock.json tsconfig.json node_modules server $app/
    rm -f $app/server/*.test.ts $app/server/*/*.test.ts

    makeWrapper ${lib.getExe nodejs_24} $out/bin/lurker-previews \
      --add-flags "$app/node_modules/tsx/dist/cli.mjs" \
      --add-flags "--tsconfig $app/tsconfig.json" \
      --add-flags "$app/server/index.ts" \
      --prefix PATH : ${lib.makeBinPath [ffmpeg-headless]} \
      --set-default UV_THREADPOOL_SIZE 8

    runHook postInstall
  '';

  meta = {
    description = "Link-preview decoder for the Lurker IRC client";
    homepage = "https://github.com/amiantos/lurker-previews";
    license = lib.licenses.mpl20;
    mainProgram = "lurker-previews";
    platforms = lib.platforms.linux;
  };
})
