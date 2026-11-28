{
  lib,
  stdenv,
  buildNpmPackage,
  fetchFromGitHub,
  fetchNpmDeps,
  fetchpatch,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  makeFontsConf,
  nodejs_22,
  chromium,
  dejavu_fonts,
  liberation_ttf,
  noto-fonts,
  noto-fonts-cjk-sans,
  noto-fonts-color-emoji,
  # The scripts upstream's Docker image covers: Latin, CJK, Thai, Arabic, emoji.
  fonts ? [dejavu_fonts liberation_ttf noto-fonts noto-fonts-cjk-sans noto-fonts-color-emoji],
  # The recorder extension posts to the API on this port, so it is baked in at
  # build time; it is also the wrapper's default PORT.
  apiPort ? 3000,
}: let
  pname = "steel-browser";
  version = "0.5.5-beta";

  src = fetchFromGitHub {
    owner = "steel-dev";
    repo = "steel-browser";
    tag = "v${version}";
    hash = "sha256-CRlDZSeyVlU8SLjdomnP5f/N6mJaHVL4V9d0f7c7hXE=";
  };

  # The duckdb npm package downloads its native addon at install time and
  # otherwise compiles all of DuckDB from source. nixpkgs' libduckdb cannot
  # stand in: the binding uses the unstable C++ API and nixpkgs never shipped
  # 1.4.2. Upstream's prebuilt addon only links libc and libstdc++, so pin it
  # to the version in package-lock.json. The name encodes the Node ABI (127 is
  # Node 22), which is why nodejs is pinned below.
  duckdbVersion = "1.4.2";
  duckdbUrl = arch: "https://npm.duckdb.org/duckdb/duckdb-v${duckdbVersion}-node-v127-linux-${arch}.tar.gz";
  duckdbX64 = fetchurl {
    url = duckdbUrl "x64";
    hash = "sha256-EqxSVw2C7rVZa6VZS090mWm2yDhXV0FXMWDyGgXOe+U=";
  };
  duckdbArm64 = fetchurl {
    url = duckdbUrl "arm64";
    hash = "sha256-6eZSuv3QUd7369bXd+QC8h1eJKqji9q0dyHBY6U34Mk=";
  };
  duckdbBinding =
    {
      x86_64-linux = duckdbX64;
      aarch64-linux = duckdbArm64;
    }.${
      stdenv.hostPlatform.system
    } or (throw "steel-browser: no prebuilt duckdb addon for ${stdenv.hostPlatform.system}");

  # The rrweb recorder extension has its own lockfile, outside the workspace,
  # and upstream's omits `resolved` and `integrity` for nearly every entry, so
  # nothing can be prefetched from it. The vendored copy is the same lockfile
  # run through npm-lockfile-fix, with identical versions; update.nu
  # regenerates it.
  recorderSourceRoot = "${src.name}/api/extensions/recorder";
  recorderLock = ''
    cp ${./recorder-package-lock.json} package-lock.json
  '';
  recorder = buildNpmPackage {
    pname = "${pname}-recorder";
    inherit version src;
    nodejs = nodejs_22;
    sourceRoot = recorderSourceRoot;
    postPatch =
      recorderLock
      + ''
        substituteInPlace src/background.js \
          --replace-fail 'http://localhost:3000/v1/events' 'http://localhost:${toString apiPort}/v1/events' \
          --replace-fail 'http://0.0.0.0:3000/v1/events' 'http://0.0.0.0:${toString apiPort}/v1/events'
        substituteInPlace manifest.json \
          --replace-fail '"http://localhost:3000/*"' '"http://localhost:${toString apiPort}/*"' \
          --replace-fail '"http://0.0.0.0:3000/*"' '"http://0.0.0.0:${toString apiPort}/*"'
      '';

    npmDeps = fetchNpmDeps {
      name = "${pname}-recorder-npm-deps";
      inherit src;
      sourceRoot = recorderSourceRoot;
      postPatch = recorderLock;
      hash = "sha256-guc1zseRAAk28ts1fO9Bn/sp/em5cIcQtlMmJya4M5c=";
    };

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r manifest.json icon.png dist $out/
      runHook postInstall
    '';
  };
in
  buildNpmPackage {
    inherit pname version src;
    nodejs = nodejs_22;

    npmDeps = fetchNpmDeps {
      name = "${pname}-npm-deps";
      inherit src;
      hash = "sha256-ol1NHgs3sEjmjj8PU6yYfl7KaI0TI65W5jpSUYTtQ2k=";
    };

    # Install scripts would fetch duckdb from the network and run husky; the
    # duckdb addon is supplied below and the other native modules ship prebuilds.
    npmRebuildFlags = ["--ignore-scripts"];

    # The live view's cast socket URL omits the session id, so the UI never
    # connects (https://github.com/steel-dev/steel-browser/issues/428).
    # REMIND-ME-TO: drop the live view patches pr_released=github:steel-dev/steel-browser#429 issue_closed=github:steel-dev/steel-browser#428
    patches = [
      (fetchpatch {
        name = "live-view-session-id.patch";
        url = "https://github.com/steel-dev/steel-browser/commit/2db64682c0a88aa42bf3092d88e504f01c80ef98.patch";
        excludes = ["*.test.ts"];
        hash = "sha256-xEHfAPw7Fix+2232P6NrmT4q+SpUP+n5KNWe9KrVuVw=";
      })
      (fetchpatch {
        name = "live-view-reload-on-session-change.patch";
        url = "https://github.com/steel-dev/steel-browser/commit/5a257fa045d9047fb1297e1091529a80e59dbe24.patch";
        hash = "sha256-PNUPo+rFBRwS8SSjulNUw/cR+et8nJo/Ct1sD6ZLhU8=";
      })
    ];

    # Chromium is launched with HOME taken from the passwd entry, ignoring the
    # environment. Chromium aborts when it cannot create its crash database
    # under $HOME/.config, which a DynamicUser's home of / guarantees, so let
    # $HOME override it.
    #
    # Persistent sessions (`persist: true`) keep their profile beside the build
    # output, which is the read-only store here; STEEL_PERSIST_DIR moves it.
    #
    # Session files live at a hard-coded /files in production, which only
    # exists in upstream's container; STEEL_FILES_DIR moves it.
    postPatch = ''
      substituteInPlace api/src/services/file.service.ts \
        --replace-fail ': "/files");' ': process.env.STEEL_FILES_DIR || "/files");'
      substituteInPlace api/src/services/cdp/cdp.service.ts \
        --replace-fail 'HOME: os.userInfo().homedir,' 'HOME: process.env.HOME || os.userInfo().homedir,'
      substituteInPlace api/src/services/session.service.ts \
        --replace-fail '? path.join(dirname(fileURLToPath(import.meta.url)), "..", "..", "user-data-dir")' \
          '? process.env.STEEL_PERSIST_DIR || path.join(dirname(fileURLToPath(import.meta.url)), "..", "..", "user-data-dir")'
    '';

    nativeBuildInputs = [autoPatchelfHook makeWrapper];
    buildInputs = [stdenv.cc.cc.lib];
    autoPatchelfIgnoreMissingDeps = ["libc.musl-*.so.1"];

    buildPhase = ''
      runHook preBuild
      # npmConfigHook only patches the root node_modules, not the workspaces'.
      patchShebangs */node_modules
      tar -xzf ${duckdbBinding} -C node_modules/duckdb/lib
      VITE_API_URL="" VITE_WS_URL="" npm run build -w ui -- --base=/ui
      npm run build -w api
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      npm prune --omit=dev --ignore-scripts

      app=$out/lib/steel-browser
      mkdir -p $app/api/extensions $app/ui
      cp -r package.json node_modules $app/
      cp -r api/package.json api/build api/node_modules $app/api/
      cp -r ${recorder} $app/api/extensions/recorder
      cp -r ui/dist $app/ui/
      rm $app/node_modules/@steel-browser/{repl,ui}

      # Steel launches Chromium with a scrubbed environment, so fonts have to be
      # wired in here. Without any, Chromium aborts in Skia on pages like
      # google.com, and NixOS's headless profiles disable /etc/fonts.
      makeWrapper ${lib.getExe chromium} $out/libexec/steel-browser/chromium \
        --set FONTCONFIG_FILE ${makeFontsConf {fontDirectories = fonts;}}

      # The UI is located relative to the working directory.
      makeWrapper ${lib.getExe nodejs_22} $out/bin/steel-browser \
        --add-flags $app/api/build/index.js \
        --chdir $app \
        --set-default NODE_ENV production \
        --set-default PORT ${toString apiPort} \
        --set-default CHROME_EXECUTABLE_PATH $out/libexec/steel-browser/chromium
      runHook postInstall
    '';

    passthru = {inherit recorder chromium;};

    meta = {
      description = "Open-source browser API for AI agents and apps";
      homepage = "https://github.com/steel-dev/steel-browser";
      license = lib.licenses.asl20;
      maintainers = [];
      mainProgram = "steel-browser";
      platforms = ["x86_64-linux" "aarch64-linux"];
    };
  }
