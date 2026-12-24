{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule rec {
  pname = "mcp-victorialogs";
  version = "1.12.0";

  src = fetchFromGitHub {
    owner = "VictoriaMetrics";
    repo = "mcp-victorialogs";
    tag = "v${version}";
    hash = "sha256-CltSsLFTeZWKcNsJwQ9w881Om3/tlHF0KoGwVOmakMs=";
  };

  vendorHash = null;

  subPackages = ["cmd/mcp-victorialogs"];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${version}"
  ];

  meta = {
    description = "Model Context Protocol server for VictoriaLogs";
    homepage = "https://github.com/VictoriaMetrics/mcp-victorialogs";
    license = lib.licenses.asl20;
    maintainers = [];
    mainProgram = "mcp-victorialogs";
  };
}
