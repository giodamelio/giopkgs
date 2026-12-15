{
  lib,
  stdenv,
  fetchurl,
}: let
  sources = lib.importJSON ./sources.json;
  source =
    sources.assets.${stdenv.hostPlatform.system}
    or (throw "hc-tui: unsupported platform ${stdenv.hostPlatform.system}");
in
  stdenv.mkDerivation {
    pname = "hc-tui-bin";
    inherit (sources) version;

    src = fetchurl {inherit (source) url hash;};

    # Release archives contain the binary and its license files at the root.
    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall

      install -Dm755 hc-tui $out/bin/hc-tui
      install -Dm644 LICENSE $out/share/licenses/hc-tui-bin/LICENSE
      install -Dm644 NOTICE $out/share/licenses/hc-tui-bin/NOTICE

      runHook postInstall
    '';

    meta = {
      description = "Terminal UI for herdr-core with a sidebar, tabs, and splits";
      homepage = "https://github.com/followcat/hc-tui";
      license = lib.licenses.asl20;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      platforms = lib.attrNames sources.assets;
      maintainers = [];
      mainProgram = "hc-tui";
    };
  }
