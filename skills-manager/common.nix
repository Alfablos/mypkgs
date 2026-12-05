{
  fetchFromGitHub,
  lib,
}:
rec {
  version = "1.45.0";

  src = fetchFromGitHub {
    owner = "xingkongliang";
    repo = "skills-manager";
    tag = "v${version}";
    hash = "sha256-hgeJ2QleYSwcvG7CJw3XJ3r4Ns+bda/j1DsON5ZQmno=";
  };

  # Both packages vendor the same src-tauri/Cargo.lock.
  cargoRoot = "src-tauri";
  cargoHash = "sha256-HFOQuFp6y3KlHvEt7nGrszVO9NAt5Sogg2fKKs6iF0M=";

  meta = {
    homepage = "https://github.com/xingkongliang/skills-manager";
    changelog = "https://github.com/xingkongliang/skills-manager/releases/tag/v${version}";
    license = lib.licenses.mit;
  };
}
