{
  lib,
  rustPlatform,
  fetchFromGitHub,
  fetchurl,
  zig_0_16,
}: let
  ghostty = fetchFromGitHub {
    owner = "ghostty-org";
    repo = "ghostty";
    rev = "1e5cdb865807abc990181efb8ebfa9122955cce2";
    hash = "sha256-WaOzgEyVokKpzYpd+TA12i8qO/4TyQPhH+RWDfvjKe0=";
  };

  # update.nu refreshes this list only when Ghostty's submodule pin changes.
  zigPackages = map (package: {
    inherit (package) name;
    src = fetchurl {inherit (package) url hash;};
  }) (lib.importJSON ./zig-deps.json);
in
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "hc-tui";
    version = "0.1.36";

    src = fetchFromGitHub {
      owner = "followcat";
      repo = "hc-tui";
      tag = "v${finalAttrs.version}";
      hash = "sha256-389IHgWDBaemgoIPC2nLorlupWyjd0TZnVLXjjj6hr4=";
    };

    cargoHash = "sha256-fvCiOZnwbNf2IuLNP0qdAuVQBu93LR8+z3acKG1AMI4=";

    sourceRoot = "source";

    nativeBuildInputs = [zig_0_16];
    dontUseZigBuild = true;
    dontUseZigCheck = true;
    dontUseZigInstall = true;
    doCheck = false;

    # The source archive leaves vendor/ghostty as an empty submodule directory.
    # Restore the pinned submodule and its Zig package cache from fixed sources;
    # Nix builds have no network access when Zig resolves build.zig.zon.
    preBuild = ''
      export ZIG_GLOBAL_CACHE_DIR="$NIX_BUILD_TOP/.zig-global-cache"
      mkdir -p "$ZIG_GLOBAL_CACHE_DIR"
      ghostty_dir="$NIX_BUILD_TOP/source/vendor/ghostty"
      echo "staging Ghostty sources in $ghostty_dir"
      cp -R ${ghostty}/. "$ghostty_dir"/
      mkdir -p "$ghostty_dir/zig-pkg"
      test -f "$ghostty_dir/build.zig"
      ${lib.concatMapStringsSep "\n" (package: ''
          mkdir -p "$ghostty_dir/zig-pkg/${package.name}"
          tar -xzf ${package.src} --strip-components=1 -C "$ghostty_dir/zig-pkg/${package.name}"
        '')
        zigPackages}
    '';

    meta = {
      description = "A terminal UI for herdr-core (hc): sidebar with live agent status, tabs, splits, herdr-style keys, local or over SSH. Unofficial";
      homepage = "https://github.com/followcat/hc-tui";
      changelog = "https://github.com/followcat/hc-tui/blob/${finalAttrs.src.rev}/CHANGELOG.md";
      license = lib.licenses.asl20;
      maintainers = with lib.maintainers; [];
      mainProgram = "hc-tui";
    };
  })
