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
  libglvnd,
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

    patches = [
      # Configurable noVNC location, loopback websockify bind, a public viewer
      # URL for reverse proxies, and one viewer at a time on the shared port.
      ./vnc.patch
      # Default and hand-placed addons live in a writable CAMOFOX_ADDONS_DIR
      # instead of the read-only install dir.
      ./addons.patch
      # Restores the /youtube/transcript route that camofox-mcp still calls.
      ./youtube.patch
      # CAMOFOX_BLOCK_WEBRTC, for when a proxy cannot carry WebRTC's UDP.
      ./webrtc.patch
      # CAMOFOX_PROFILE_UPGRADE, so a Camoufox bump keeps existing profiles.
      ./profile-upgrade.patch
      # Keeps the virtual display alive until Firefox has exited, so a close
      # does not lose storage written just before it.
      ./close-race.patch
      # CAMOFOX_FIREFOX_PREFS, a JSON object of Firefox prefs for every launch.
      ./firefox-prefs.patch
      # Extensions for a single userId under CAMOFOX_ADDONS_DIR/profiles, with
      # /extensions routes to install them by name from the operator's
      # CAMOFOX_EXTENSIONS catalog, list and remove.
      ./profile-extensions.patch
      # Tab requests and connected VNC viewers keep a session from expiring,
      # and the VNC timeout restarts when the last viewer leaves.
      ./session-activity.patch
    ];

    # The postinstall downloads Camoufox; swagger-ui-dist's pulls in Scarf
    # install analytics.
    npmFlags = ["--ignore-scripts"];

    nativeBuildInputs = [makeWrapper];

    # Backport of camoufox-js 0.12.0's fix (apify/camoufox-js#316); 0.11.x
    # flattens addon archives, leaving uBlock Origin's manifest pointing at
    # files that are no longer in their subdirectories.
    preBuild = ''
      substituteInPlace node_modules/camoufox-js/dist/pkgman.js \
        --replace-fail 'zip.extractEntryTo(entry, extractPath, false, true);' \
          'zip.extractEntryTo(entry, extractPath, true, true);'
    '';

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

      # libglvnd goes on LD_LIBRARY_PATH because Camoufox's libxul dlopens
      # libEGL.so.1 by name and only its launcher has libglvnd in its RPATH;
      # without it WebGL never starts.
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
        --prefix PATH : ${lib.makeBinPath [xorg-server x11vnc python3Packages.websockify]} \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [libglvnd]}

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
