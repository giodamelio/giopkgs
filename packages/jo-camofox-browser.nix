{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs,
  python3,
  xorg-server,
  x11vnc,
  python3Packages,
  novnc,
  procps,
  gawk,
  # A Camoufox bundle with version.json, properties.json and fontconfig/ beside
  # its executable, e.g. camoufox-bin from github:maximoffua/camoufox-nix. It
  # is left to the consumer, who passes it with override or sets
  # CAMOUFOX_EXECUTABLE at runtime.
  camoufox ? null,
}:
buildNpmPackage rec {
  pname = "jo-camofox-browser";
  version = "1.19.0";

  src = fetchFromGitHub {
    owner = "jo-inc";
    repo = "camofox-browser";
    tag = "v${version}";
    hash = "sha256-pTfAcYBgXGCvZfxXTduqOHjx3+w0jB/zv3sPs26476E=";
  };

  npmDepsHash = "sha256-cXgDqwO8HgtQsWI5tXFcV1ordbiS/Xeo0ZFzuhFOj68=";

  # The postinstall downloads Camoufox, and the dev dependencies' install
  # scripts compile native code that the server never loads. better-sqlite3,
  # the one native runtime dependency, is built explicitly below.
  npmFlags = ["--ignore-scripts"];
  # The Makefile only fetches browser binaries for upstream's Docker image.
  dontBuild = true;

  nativeBuildInputs = [makeWrapper python3];

  # The VNC watcher assumes Debian's noVNC location, and orphan cleanup only
  # recognises Xvfb under /usr/bin.
  postPatch = ''
    substituteInPlace plugins/vnc/vnc-watcher.sh \
      --replace-fail 'NOVNC_DIR="/usr/share/novnc"' 'NOVNC_DIR="${novnc}/share/webapps/novnc"'
    substituteInPlace lib/process-ownership.js \
      --replace-fail '\/usr\/bin\/Xvfb\b' '\/bin\/Xvfb\b'
  '';

  installPhase = ''
    runHook preInstall

    npm prune --omit=dev --ignore-scripts
    npm rebuild better-sqlite3 --build-from-source --offline

    app=$out/lib/camofox-browser
    mkdir -p $app
    cp -r package.json server.js plugin.js openclaw.plugin.json camofox.config.json \
      openapi.json bin lib mcp plugins node_modules $app/

    makeWrapper ${lib.getExe nodejs} $out/bin/camofox-browser \
      --add-flags $app/server.js \
      ${
      if camoufox != null
      then "--set-default CAMOUFOX_EXECUTABLE ${lib.getExe camoufox}"
      # Without a browser the server silently downloads 1.3 GB of Camoufox
      # into ~/.cache instead of failing.
      else "--run ${lib.escapeShellArg ''[ -n "''${CAMOUFOX_EXECUTABLE:-}" ] || { echo "camofox-browser: set CAMOUFOX_EXECUTABLE or override the package's camoufox argument" >&2; exit 1; }''}"
    } \
      --set-default CAMOFOX_CRASH_REPORT_ENABLED false \
      --prefix PATH : ${lib.makeBinPath [xorg-server x11vnc python3Packages.websockify procps gawk]}

    makeWrapper ${lib.getExe nodejs} $out/bin/camofox-browser-mcp \
      --add-flags $app/mcp/server.mjs

    runHook postInstall
  '';

  passthru = {inherit camoufox;};

  meta = {
    description = "Headless Camoufox server for AI agents, with a REST API and MCP server";
    homepage = "https://github.com/jo-inc/camofox-browser";
    license = lib.licenses.mit;
    maintainers = [];
    mainProgram = "camofox-browser";
    platforms = ["x86_64-linux" "aarch64-linux"];
  };
}
