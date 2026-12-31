# Lurker, a self-hosted IRC client/bouncer: https://github.com/amiantos/lurker
#
# Upstream only ships a Docker image. The server runs straight from TypeScript
# under tsx (no build step), so this keeps the source tree plus production
# node_modules, and adds the Vue client built separately (it has its own
# package-lock.json).
#
# Two entrypoints: `lurker` (web app + API) and `lurker-engine` (optional
# process that holds IRC connections across app restarts).
{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs_24,
  python3,
}: let
  version = "2.9.1";

  src = fetchFromGitHub {
    owner = "amiantos";
    repo = "lurker";
    tag = "v${version}";
    hash = "sha256-KGButfsVMCFRMwIwm75quNkUfBn6s6g4WpfCorrTAzs=";
  };

  # vue_client imports ../shared and extends ../tsconfig.base.json, so build it
  # in place inside the full source tree.
  client = buildNpmPackage {
    pname = "lurker-client";
    inherit version src;
    nodejs = nodejs_24;
    sourceRoot = "${src.name}/vue_client";
    npmDepsHash = "sha256-0zLBEC7iaFC0HslliFIrkvZss09LFBMIHB7DAk3+c7o=";

    installPhase = ''
      runHook preInstall
      cp -r dist $out
      runHook postInstall
    '';
  };
in
  buildNpmPackage {
    pname = "lurker";
    inherit version src;
    nodejs = nodejs_24;
    npmDepsHash = "sha256-HuktrARZ4V1j+1lMwYxIlQuxxAB6rXg83z1IZz/KVQw=";

    # better-sqlite3 can't download a prebuild in the sandbox; node-gyp builds it.
    nativeBuildInputs = [makeWrapper python3];

    dontNpmBuild = true;

    installPhase = ''
      runHook preInstall

      npm prune --omit=dev --no-save $npmFlags

      app=$out/lib/lurker
      mkdir -p $app/vue_client $out/bin
      cp -r package.json package-lock.json tsconfig.json tsconfig.base.json \
        node_modules server shared tools $app/
      cp -r ${client} $app/vue_client/dist

      # tsx reads tsconfig.json from the working directory, which is the state
      # directory at run time, so name it explicitly.
      for entry in server:server/server.ts engine:server/engine.ts recovery-link:tools/recovery-link.ts; do
        name=''${entry%%:*}
        script=''${entry#*:}
        [ "$name" = server ] && bin=lurker || bin=lurker-$name
        makeWrapper ${lib.getExe nodejs_24} $out/bin/$bin \
          --add-flags "$app/node_modules/tsx/dist/cli.mjs" \
          --add-flags "--tsconfig $app/tsconfig.json" \
          --add-flags "$app/$script" \
          --set-default NODE_ENV production
      done

      runHook postInstall
    '';

    passthru = {inherit client;};

    meta = {
      description = "Self-hosted IRC client and bouncer with a Vue web UI";
      homepage = "https://github.com/amiantos/lurker";
      license = lib.licenses.mpl20;
      mainProgram = "lurker";
      platforms = lib.platforms.linux;
    };
  }
