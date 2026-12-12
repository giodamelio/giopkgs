{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  jdk_headless,
  jq,
}:
buildNpmPackage rec {
  pname = "azad-extension-firefox-port";
  version = "1.16.28-unstable-2026-12-11";

  src = fetchFromGitHub {
    owner = "philipmulcahy";
    repo = "azad";
    rev = "3ff49a2a6e4320dff3d10c5d9a394152abc9f1b1";
    hash = "sha256-WTEsZci6w2QqUcloF9A7qjqm5wn6u2p+ikPI+IlA7So=";
  };

  npmDepsHash = "sha256-aAkTy1H3QTHo2u8XWgpQCOronqxnAcAOtuigZ2LwHFQ=";

  # A "Since <year> until today" control that scrapes every year from the
  # chosen one in a single run, so one table and CSV cover the whole span.
  patches = [./since-year.patch];

  nativeBuildInputs = [jdk_headless];

  # The source tree has no .git, so stamp the pinned rev instead of shelling out to git.
  # npm 7+ no longer exports npm_package_description, which webpack.config.js reads into the manifest.
  # Firefox ignores service_worker backgrounds and needs a fixed gecko id for storage to persist.
  postPatch = ''
    substituteInPlace utils/updateGitHashFile.js \
      --replace-fail "'git rev-parse HEAD'" "'echo ${src.rev}'" \
      --replace-fail "'git status --porcelain=v2'" "'true'"

    ${lib.getExe jq} --slurpfile pkg package.json \
      '.description = $pkg[0].description
      | .background.scripts = ["background.bundle.js"]
      | .browser_specific_settings.gecko = {id: "azad@giodamelio.github.io", strict_min_version: "128.0"}' \
      src/manifest.json > manifest.json.new
    mv manifest.json.new src/manifest.json
  '';

  installPhase = ''
    runHook preInstall
    cp -r build $out
    runHook postInstall
  '';

  passthru.updatePolicy = "branch";

  meta = {
    description = "Amazon Order History Reporter browser extension, patched to load in Firefox";
    homepage = "https://github.com/philipmulcahy/azad";
    license = lib.licenses.asl20;
    maintainers = [];
  };
}
