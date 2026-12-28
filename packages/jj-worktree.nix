{
  lib,
  rustPlatform,
  fetchFromGitHub,
  git,
  jujutsu,
}:
rustPlatform.buildRustPackage rec {
  pname = "jj-worktree";
  version = "0.3.0";

  src = fetchFromGitHub {
    owner = "kawaz";
    repo = "jj-worktree";
    tag = "v${version}";
    hash = "sha256-UKpHugVfVYUsXQ3o/S9qsii39V731d6UCzuPqQ4ww0I=";
  };

  cargoHash = "sha256-fKM0bg8wVLoQwZCHgwE1uuZoDX47DAdxS1hqEyP2htg=";

  nativeCheckInputs = [
    git
    jujutsu
  ];

  meta = {
    description = "Git shim that translates worktree operations to jj workspace commands";
    homepage = "https://github.com/kawaz/jj-worktree";
    license = lib.licenses.mit;
    maintainers = [];
    mainProgram = "jj-worktree";
  };
}
