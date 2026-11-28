{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:
buildNpmPackage {
  pname = "steel-mcp";
  version = "2.0.1-unstable-2026-10-19";

  src = fetchFromGitHub {
    owner = "steel-dev";
    repo = "steel-mcp-server";
    rev = "f28a17571b10053e3df5e4bbbc4d3bc30f58ba39";
    hash = "sha256-QEi4HQswNcJlrssSuGe83q+RrZLMYu4Crp9Eks4bZpY=";
  };

  npmDepsHash = "sha256-1NIWtGZKkoYn6HB1DSdT6vdsT3cvCQE6MV0pfJpkkTs=";

  # 3.0.0 is on main but untagged.
  # REMIND-ME-TO: switch back to tagged releases (tag = "v${version}", drop updatePolicy) tag_exists=github:steel-dev/steel-mcp-server@>=3.0.0
  passthru.updatePolicy = "branch";

  meta = {
    description = "MCP server for Steel browsers: read, screenshot and act on any website";
    homepage = "https://github.com/steel-dev/steel-mcp-server";
    license = lib.licenses.mit;
    maintainers = [];
    mainProgram = "steel-mcp";
  };
}
