{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  runCommand,
  makeWrapper,
  nodejs,
  xorg-server,
  x11vnc,
  python3Packages,
  novnc,
  # A Camoufox bundle with version.json, properties.json and fontconfig/ beside
  # its executable, e.g. camoufox-bin from github:maximoffua/camoufox-nix. It
  # is left to the consumer, who passes it with override or points
  # CAMOUFOX_INSTALL_DIR at a Camoufox release directory at runtime.
  camoufox ? null,
}: let
  # camoufox-js resolves everything from CAMOUFOX_INSTALL_DIR and launches
  # camoufox-bin from it, while Nix bundles expose a wrapped bin/camoufox.
  camoufoxInstallDir = runCommand "camoufox-install-dir" {} ''
    mkdir -p $out
    exe=${lib.getExe camoufox}
    for entry in "$(dirname "$exe")"/*; do
      ln -s "$entry" $out/
    done
    ln -sf "$exe" $out/camoufox-bin
  '';
in
  buildNpmPackage rec {
    pname = "camofox-browser";
    version = "2.5.0";

    src = fetchFromGitHub {
      owner = "redf0x1";
      repo = "camofox-browser";
      tag = "v${version}";
      hash = "sha256-PlrBJa/SDYEVDULwkVSnLhan9nGCKUw4h9g6GcFr8NQ=";
    };

    npmDepsHash = "sha256-ZljqQZTZKDxBPiP4DrmRPY4LHQ5zfXq8KIKTtapcH94=";

    # Configurable noVNC location, loopback websockify bind, a public viewer URL
    # for reverse proxies, and one viewer at a time on the shared port.
    patches = [./vnc.patch];

    # The postinstall downloads Camoufox; swagger-ui-dist's pulls in Scarf
    # install analytics.
    npmFlags = ["--ignore-scripts"];

    nativeBuildInputs = [makeWrapper];

    # These two "unit" suites create real tabs and need an installed Camoufox,
    # which the build sandbox does not have.
    doCheck = true;
    checkPhase = ''
      runHook preCheck
      npx jest --runInBand tests/unit \
        --testPathIgnorePatterns 'tests/unit/(cookies|security)\.test\.js$'
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall

      npm prune --omit=dev --ignore-scripts

      app=$out/lib/camofox-browser
      mkdir -p $app
      cp -r package.json openclaw.plugin.json bin dist node_modules $app/

      makeWrapper ${lib.getExe nodejs} $out/bin/camofox-browser \
        --add-flags $app/bin/camofox-browser.js \
        ${
        if camoufox != null
        then "--set-default CAMOUFOX_INSTALL_DIR ${camoufoxInstallDir}"
        # Without a browser camoufox-js silently downloads Camoufox into
        # ~/.cache instead of failing.
        else "--run ${lib.escapeShellArg ''[ -n "''${CAMOUFOX_INSTALL_DIR:-}" ] || { echo "camofox-browser: set CAMOUFOX_INSTALL_DIR or override the package's camoufox argument" >&2; exit 1; }''}"
      } \
        --set-default CAMOFOX_NOVNC_PATH ${novnc}/share/webapps/novnc \
        --prefix PATH : ${lib.makeBinPath [xorg-server x11vnc python3Packages.websockify]}

      runHook postInstall
    '';

    passthru = {inherit camoufox;};

    meta = {
      description = "Anti-detection Camoufox browser server for AI agents, with a REST API";
      homepage = "https://github.com/redf0x1/camofox-browser";
      license = lib.licenses.mit;
      maintainers = [];
      mainProgram = "camofox-browser";
      platforms = ["x86_64-linux" "aarch64-linux"];
    };
  }
