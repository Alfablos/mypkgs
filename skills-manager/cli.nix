{
  lib,
  stdenv,
  callPackage,
  rustPlatform,
  pkg-config,
  openssl,
  dbus,
  webkitgtk_4_1,
}:
let
  common = callPackage ./common.nix { };

  # The CLI lives in the same crate as the Tauri app, whose build scripts add
  # webkit/gtk link flags to every binary. The CLI imports no symbol from any
  # of these, so drop them and keep the GUI stack out of the runtime closure.
  guiLibraries = [
    "libcairo-gobject.so.2"
    "libcairo.so.2"
    "libgdk-3.so.0"
    "libgdk_pixbuf-2.0.so.0"
    "libgio-2.0.so.0"
    "libglib-2.0.so.0"
    "libgobject-2.0.so.0"
    "libgtk-3.so.0"
    "libjavascriptcoregtk-4.1.so.0"
    "libpango-1.0.so.0"
    "libsoup-3.0.so.0"
    "libwebkit2gtk-4.1.so.0"
  ];
in
rustPlatform.buildRustPackage {
  pname = "skills-manager-cli";
  inherit (common) version src cargoRoot cargoHash;
  buildAndTestSubdir = common.cargoRoot;

  cargoBuildFlags = [
    "--bin"
    "skills-manager-cli"
  ];

  # tauri's generate_context! (compiled into the shared lib) wants the
  # frontend dist to exist; the CLI never serves it, so skip the npm build.
  postPatch = ''
    mkdir -p dist
    echo '<!doctype html>' > dist/index.html
  '';

  nativeBuildInputs = [ pkg-config ];

  # Build-time only on Linux: the webkit/gtk sys crates must find their
  # libraries to compile, but see guiLibraries above.
  buildInputs = [
    openssl
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    dbus
    webkitgtk_4_1
  ];

  # git2 asks for vendored OpenSSL; link the system one instead.
  env.OPENSSL_NO_VENDOR = 1;

  # Tests touch $HOME, the keyring and the network.
  doCheck = false;

  # Before fixupPhase, so its RPATH shrinking also drops the GUI store paths.
  postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf ${lib.concatMapStringsSep " " (l: "--remove-needed ${l}") guiLibraries} \
      "$out/bin/skills-manager-cli"
  '';

  # The binary is linked with BIND_NOW, so a missing symbol aborts at startup:
  # running it proves the dropped libraries really were unused.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$TMPDIR" "$out/bin/skills-manager-cli" --help > /dev/null
    HOME="$TMPDIR" "$out/bin/skills-manager-cli" --json skills list > /dev/null
    runHook postInstallCheck
  '';

  meta = common.meta // {
    description = "Headless CLI for Skills Manager, the AI agent skills manager";
    mainProgram = "skills-manager-cli";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
