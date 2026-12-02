# immich-dev-nix

Nix dev shell for building the [Immich](https://github.com/immich-app/immich) mobile app on NixOS.

Immich pins its toolchain with mise. This flake provides mise, the Android SDK and an emulator, and lets mise install the pinned Flutter, Java and Rust.

Requires NixOS with `programs.nix-ld.enable = true`. x86_64-linux only.

## Usage

```sh
git clone https://github.com/immich-app/immich
git clone https://github.com/willmartian/immich-dev-nix
cd immich
echo 'use flake ../immich-dev-nix' > .envrc
echo .envrc >> .git/info/exclude
direnv allow

mise //mobile:install
immich-codegen

cd mobile
eval "$(mise env)"
immich-emulator &
flutter run
```

Run `immich-codegen` again after switching branches.

## Notes

- `immich-codegen` wraps `mise //mobile:codegen`. ffigen needs extra include paths, which break NDK builds if set globally.
- mise is pinned here because nixpkgs' version can't read the repo's lockfile. Bump it if mise complains about the lockfile version.
- Android platforms are fixed at build time. If Gradle tries to install one, add it to `platformVersions`.
- Ruby is disabled; it's only needed for iOS.
