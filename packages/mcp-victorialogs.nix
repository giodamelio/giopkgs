{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule rec {
  pname = "mcp-victorialogs";
  version = "1.11.0";

  src = fetchFromGitHub {
    owner = "VictoriaMetrics";
    repo = "mcp-victorialogs";
    tag = "v${version}";
    hash = "sha256-F61g7Br7sR8b9Bbi/ZBbBE3ZfeogXyY5lxpa/0ayHFI=";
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
