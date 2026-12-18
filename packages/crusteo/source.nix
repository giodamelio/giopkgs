{
  fetchFromGitHub,
  rustPlatform,
}: let
  version = "0.3.2";

  src = fetchFromGitHub {
    owner = "chicagobuss";
    repo = "crusteo";
    tag = "v${version}";
    hash = "sha256-x3f5ldx/pC8vsL9S2GiVOxbfXfVZL3oFyDYhLb+MPwQ=";
  };
in {
  inherit version src;

  # One vendor tree for the whole workspace, so crusteo, crusteo-reef and
  # crusteo-burrow cannot disagree about a dependency.
  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit src;
    name = "crusteo-${version}";
    hash = "sha256-OKrrxtexDC/lfJmTXrfFv37YvrtHKjfnCSrBFcRHVqc=";
  };
}
