{
  lib,
  stdenv,
  callPackage,
  rustPlatform,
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
let
  common = callPackage ./common.nix { };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "skills-manager";
  inherit (common) version src cargoRoot cargoHash;
  buildAndTestSubdir = common.cargoRoot;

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

  # cargo-tauri.hook installs only the GUI from the .deb bundle. The app is
  # meant to ship with its CLI (it publishes a copy to ~/.skills-manager/bin
  # for agents to call), so install it here too. Headless hosts should use
  # ./cli.nix instead, which has no GUI libraries in its closure.
  postInstall = ''
    install -Dm755 target/${stdenv.hostPlatform.rust.cargoShortTarget}/release/skills-manager-cli \
      -t "$out/bin"
  '';

  meta = common.meta // {
    description = "Desktop app to manage AI agent skills across coding tools";
    mainProgram = "skills-manager";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
