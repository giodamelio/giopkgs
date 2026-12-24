{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule rec {
  pname = "tk";
  version = "0-unstable-2026-12-17";

  src = fetchFromGitHub {
    owner = "h2oai";
    repo = "tk";
    rev = "19bf75cc45929b3bf05cf7f5a1411e13404a8bb2";
    hash = "sha256-QHU/947zQkTjaVxhyYc45onZzzDh/ddDykzKidSZhv0=";
  };

  vendorHash = "sha256-dUswAHBnOusQsYxI6ImYmGRj1HdaVye+JndfofeYLjs=";

  ldflags = [
    "-s"
    "-w"
  ];

  passthru.updatePolicy = "branch";

  meta = {
    description = "Minimal graph-based issue tracker for long-horizon AI agent tasks";
    homepage = "https://github.com/h2oai/tk";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [];
    mainProgram = "tk";
  };
}
