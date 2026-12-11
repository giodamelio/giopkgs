{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:
buildNpmPackage rec {
  pname = "camofox-mcp";
  version = "1.17.0";

  src = fetchFromGitHub {
    owner = "redf0x1";
    repo = "camofox-mcp";
    tag = "v${version}";
    hash = "sha256-gCkV3A9LGXI2For8wqsg2B2SQ/lRtPyHlP1jK2Xyx7Y=";
  };

  patches = [
    # Opt-in CAMOFOX_HTTP_USER_ID_HEADER: confines each HTTP caller to its own
    # `<header>.<userId>` namespace on the browser server. Written to be upstreamed.
    ./grant-namespace.patch
    # Opt-in CAMOFOX_HTTP_SESSION_HEADER: a `<user>.<session>` sub-namespace
    # with its own profiles, plus install/list/remove_extension tools for
    # camofox-browser's per-profile extension routes, by catalog name only.
    ./session-namespace.patch
  ];

  npmDepsHash = "sha256-Epg4GLzpRHu6ZBGxiufFrt1jQ2lZHKgHd0adnKOsths=";

  # Only esbuild and fsevents have install scripts, and neither is needed to build or test.
  npmFlags = ["--ignore-scripts"];

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    npm test
    runHook postCheck
  '';

  meta = {
    description = "Anti-detection browser MCP server backed by a camofox-browser server";
    homepage = "https://github.com/redf0x1/camofox-mcp";
    changelog = "https://github.com/redf0x1/camofox-mcp/blob/v${version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = [];
    mainProgram = "camofox-mcp";
  };
}
