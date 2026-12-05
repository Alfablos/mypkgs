---
title: "Packaging skills-manager (Tauri): desktop vs headless CLI"
author: Antonio
date: 2026-12-05
branch: master
cost: { minutes: 26, tokens: 31775 }
touches:
  - flake.nix
  - skills-manager.nix
  - skills-manager/cli.nix
  - skills-manager/common.nix
  - skills-manager/desktop.nix
---

Packages: skills-manager/{common,desktop,cli}.nix -> .#skills-manager and .#skills-manager-cli.

## Decided
- Split like openknowledge/: common.nix holds version, src hash, cargoRoot and cargoHash (both packages vendor the same src-tauri/Cargo.lock, so one cargoHash serves both).
- Desktop (.#skills-manager) keeps shipping skills-manager-cli: the owner's call, because the app is meant to run with its CLI (it publishes a copy to ~/.skills-manager/bin for agents).
- Headless CLI (.#skills-manager-cli) exists so headless hosts don't pull in GUI libraries. The CLI covers repo/agents/skills/presets/git/projects. GUI-only: most settings, marketplace browse, agent workspace, scan, background auto-updater/file watcher/auto-backup.
- CLI build: cargoBuildFlags --bin skills-manager-cli, no npm; a placeholder dist/index.html satisfies tauri's generate_context!. Then patchelf --remove-needed on the 12 webkit/gtk/glib/soup/cairo/pango libs before fixupPhase, so RPATH shrinking drops their store paths. Closure went from ~915 MiB to ~74 MiB.
- The CLI imports zero symbols from those libs (nm -D --undefined-only). The binary is BIND_NOW, so the installCheckPhase run (--help, --json skills list) fails the build if one becomes genuinely needed.
- Desktop: tauri.conf.json is patched to disable createUpdaterArtifacts (it needs upstream's signing key; self-update can't work in the store anyway). OPENSSL_NO_VENDOR=1 because git2 asks for vendored-openssl.

## Tried and ruled out
- Adding -Wl,--as-needed to drop the GUI libs: rustc already passes it by default (rustc --print link-args), and the libs were still listed as NEEDED. Ubuntu's toolchain explains nothing here.
- Making tauri an optional Cargo feature via a patch: not needed given the patchelf approach, and it would be a large patch to maintain on every bump.

## Watch out
- Tray icon: libappindicator-sys dlopen()s libayatana-appindicator3, so it never lands in RPATH and the app panics at startup. The desktop package's preFixup adds it to LD_LIBRARY_PATH through gappsWrapperArgs. Any Tauri app with tray-icon needs this.
- guiLibraries in cli.nix is a hard-coded list. On a version bump, a newly added GUI lib would silently stay in the CLI's dependencies; check with `nix path-info -r .#skills-manager-cli | grep -E 'webkit|gtk'`.
- On a bump, update version plus three hashes (src, npmDeps in desktop.nix, cargoHash). A full build takes ~12 min.
