{
  fetchFromGitHub,
  rustPlatform,
}: let
  version = "0.3.3";

  src = fetchFromGitHub {
    owner = "chicagobuss";
    repo = "crusteo";
    tag = "v${version}";
    hash = "sha256-7LefHJBdoLjlTr+uPOtwb7XmoqDhY7h9rpR8OOmcsvU=";
  };
in {
  inherit version src;

  # One vendor tree for the whole workspace, so crusteo, crusteo-reef and
  # crusteo-burrow cannot disagree about a dependency.
  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit src;
    name = "crusteo-${version}";
    hash = "sha256-bEcFFawKxDK8D28Xd8zfwOwrQH8qAw8xVCLQkQPqNl4=";
  };
}
