{
  description = "Dev shell for the Immich mobile app on NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowUnfree = true;
          android_sdk.accept_license = true;
        };
      };
      inherit (pkgs) lib;

      ndkVersion = "28.2.13676358";

      android = pkgs.androidenv.composeAndroidPackages {
        platformVersions = [ "33" "34" "35" "36" ];
        buildToolsVersions = [ "35.0.0" "36.0.0" ];
        includeNDK = true;
        ndkVersions = [ ndkVersion ];
        cmakeVersions = [ "3.22.1" ];
      };
      sdk = "${android.androidsdk}/libexec/android-sdk";

      # Separate SDK so the system image is only fetched for one API level.
      emulatorSdk = (pkgs.androidenv.composeAndroidPackages {
        platformVersions = [ "36" ];
        includeEmulator = true;
        includeSystemImages = true;
        systemImageTypes = [ "google_apis" ];
        abiVersions = [ "x86_64" ];
      }).androidsdk;

      immich-emulator = pkgs.writeShellApplication {
        name = "immich-emulator";
        runtimeInputs = [ emulatorSdk ];
        text = ''
          export ANDROID_HOME=${emulatorSdk}/libexec/android-sdk
          export ANDROID_SDK_ROOT=$ANDROID_HOME
          if ! emulator -list-avds | grep -qx immich; then
            echo no | avdmanager create avd --name immich --device pixel_7 \
              --package "system-images;android-36;google_apis;x86_64"
          fi
          exec emulator -avd immich -gpu host "$@"
        '';
      };

      # ffigen loads libclang directly, so nothing adds the usual include paths.
      immich-codegen = pkgs.writeShellApplication {
        name = "immich-codegen";
        text = ''
          export C_INCLUDE_PATH=${pkgs.glibc.dev}/include:${pkgs.llvmPackages.libclang.lib}/lib/clang/${lib.versions.major pkgs.llvmPackages.libclang.version}/include
          exec mise //mobile:codegen "$@"
        '';
      };

      # nixpkgs' mise lags behind the lockfile version the repo uses.
      mise = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
        pname = "mise";
        version = "2026.12.1";
        src = pkgs.fetchurl {
          url = "https://github.com/jdx/mise/releases/download/v${finalAttrs.version}/mise-v${finalAttrs.version}-linux-x64-musl.tar.gz";
          hash = "sha256-iG4aoYq2+NALEtGYZKP/GszJdHOreOfbyT/Z+bRkjLQ=";
        };
        installPhase = "install -Dm755 bin/mise $out/bin/mise";
      });
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          mise
          immich-codegen
          immich-emulator
          android.androidsdk
          pkgs.clang
          pkgs.git
          pkgs.unzip
          pkgs.which
        ];

        ANDROID_HOME = sdk;
        ANDROID_SDK_ROOT = sdk;
        ANDROID_NDK_HOME = "${sdk}/ndk/${ndkVersion}";
        GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${sdk}/build-tools/36.0.0/aapt2";

        # Run mise's prebuilt binaries against this flake's glibc, not the host's.
        NIX_LD = lib.fileContents "${pkgs.stdenv.cc}/nix-support/dynamic-linker";
        NIX_LD_LIBRARY_PATH = lib.makeLibraryPath [
          pkgs.stdenv.cc.cc.lib
          pkgs.zlib
          pkgs.openssl
        ];

        MISE_LOCKED = "1";
        MISE_NODE_COMPILE = "0";
        MISE_DISABLE_TOOLS = "ruby";
      };
    };
}
