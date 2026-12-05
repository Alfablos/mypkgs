{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchNpmDeps,
  cargo-tauri,
  nodejs,
  npmHooks,
  pkg-config,
  wrapGAppsHook3,
  jq,
  moreutils,
  openssl,
  dbus,
  glib-networking,
  libayatana-appindicator,
  webkitgtk_4_1,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "skills-manager";
  version = "1.45.0";

  src = fetchFromGitHub {
    owner = "xingkongliang";
    repo = "skills-manager";
    tag = "v${finalAttrs.version}";
    hash = "sha256-hgeJ2QleYSwcvG7CJw3XJ3r4Ns+bda/j1DsON5ZQmno=";
  };

  cargoRoot = "src-tauri";
  buildAndTestSubdir = finalAttrs.cargoRoot;
  cargoHash = "sha256-HFOQuFp6y3KlHvEt7nGrszVO9NAt5Sogg2fKKs6iF0M=";

  npmDeps = fetchNpmDeps {
    name = "${finalAttrs.pname}-${finalAttrs.version}-npm-deps";
    inherit (finalAttrs) src;
    hash = "sha256-kpVo14u3Kz5YudXZebKv9/rZ+WNgbDrTFKYR80mOjHA=";
  };

  # The in-app updater cannot replace files in the Nix store, and building its
  # artifacts requires upstream's signing key.
  postPatch = ''
    jq '.bundle.createUpdaterArtifacts = false | .plugins.updater.endpoints = []' \
      src-tauri/tauri.conf.json | sponge src-tauri/tauri.conf.json
  '';

  nativeBuildInputs = [
    cargo-tauri.hook
    nodejs
    npmHooks.npmConfigHook
    pkg-config
    jq
    moreutils
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ wrapGAppsHook3 ];

  buildInputs = [
    openssl
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    dbus
    glib-networking
    libayatana-appindicator
    webkitgtk_4_1
  ];

  # git2 asks for vendored OpenSSL; link the system one instead.
  env.OPENSSL_NO_VENDOR = 1;

  # The tray icon dlopen()s libayatana-appindicator3 at runtime, so it never
  # ends up in the RPATH; expose it through the wrapGAppsHook wrapper.
  preFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libayatana-appindicator ]}
    )
  '';

  # Tests touch $HOME, the keyring and the network.
  doCheck = false;

  # cargo-tauri.hook installs only the GUI from the .deb bundle.
  postInstall = ''
    install -Dm755 target/${stdenv.hostPlatform.rust.cargoShortTarget}/release/skills-manager-cli \
      -t "$out/bin"
  '';

  meta = {
    description = "Desktop app to manage AI agent skills across coding tools";
    homepage = "https://github.com/xingkongliang/skills-manager";
    changelog = "https://github.com/xingkongliang/skills-manager/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "skills-manager";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
