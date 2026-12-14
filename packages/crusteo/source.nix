{
  fetchFromGitHub,
  rustPlatform,
}: let
  version = "0.3.0";

  src = fetchFromGitHub {
    owner = "chicagobuss";
    repo = "crusteo";
    tag = "v${version}";
    hash = "sha256-2kMB4OGUKbitMNjmJU5RRT0tPDJN4Cx78DjNTnvxdjU=";
  };
in {
  inherit version src;

  # One vendor tree for the whole workspace, so crusteo, crusteo-reef and
  # crusteo-burrow cannot disagree about a dependency.
  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit src;
    name = "crusteo-${version}";
    hash = "sha256-tO7dqe1kKwfc6PRYr4g0kofjltiRG0aGZx6dw6WtPmk=";
  };
}
