{ inputs }:

let
  # Pulls a single package forward from nixpkgs-unstable, globally, for every
  # `pkgs.<name>` reference. Only worth it when something needs the override
  # to apply implicitly (e.g. a module that reaches for `pkgs.foo` on its
  # own) or as a base to build further overrides on (see claude-code below).
  # A module that references the package directly can just use
  # `pkgs.unstable.<name>` instead of adding an overlay here.
  unstableOverlay = packageName: (final: prev: { ${packageName} = final.unstable.${packageName}; });
in
[
  # nixpkgs-unstable, imported once per package set with the same config, as
  # `pkgs.unstable`.
  (final: prev: {
    unstable = import inputs.nixpkgs-unstable {
      system = final.stdenv.hostPlatform.system;
      inherit (prev) config;
    };
  })

  # Base for the release pin below; drop with it.
  (unstableOverlay "claude-code")
  (unstableOverlay "antigravity-cli")

  # rotor, built against this nixpkgs, as `pkgs.rotor`.
  inputs.rotor.overlays.default

  # Local packages, one per nix/packages/<name>.nix or <name>/package.nix, as
  # `pkgs.local.<name>`. The flake exports the same set as `packages`.
  (final: prev: {
    local = final.lib.packagesFromDirectoryRecursive {
      inherit (final) callPackage;
      directory = ../packages;
    };
  })

  # nixpkgs-unstable still lags Anthropic's own binary releases by days-to-weeks.
  # Anthropic publishes every version straight to GCS with a manifest.json of
  # per-platform checksums (same source nixpkgs' update.sh pulls from), so pin
  # directly to that instead of waiting on the next nixpkgs bump. To refresh:
  #   curl -fsSL "$BASE_URL/latest"                    # -> current version
  #   curl -fsSL "$BASE_URL/<version>/manifest.json"   # -> per-platform checksums
  # and update `version`/`checksums` below to match.
  # Drop once nixpkgs-unstable's claude-code keeps up with releases.
  (final: prev: {
    claude-code = prev.claude-code.overrideAttrs (
      old:
      let
        version = "2.1.332";
        baseUrl = "https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases";
        checksums = {
          "darwin-arm64" = "5b8214f8f082f3187420b27b4063b9b4f4d9412cd66ea436d6d1966ad582700f";
          "darwin-x64" = "3ceb285194091d45b150561ac5d58ab5a58cddcdc6d086f883039a652c037cfa";
          "linux-arm64" = "50c305fcb8912851ce774429131d94ed6f84edbe3d8d0ed7a59dade5d893acc0";
          "linux-x64" = "a2df1f41bb00250992926420d0063f89b127cb81abdd284dbefb80c50ff1d026";
        };
        platformKey = "${final.stdenv.hostPlatform.node.platform}-${final.stdenv.hostPlatform.node.arch}";
      in
      {
        inherit version;
        src = final.fetchurl {
          url = "${baseUrl}/${version}/${platformKey}/claude";
          sha256 = checksums.${platformKey};
        };
        # Anthropic now serves this release's binary uncompressed; nixpkgs'
        # installPhase still assumes the old .zst-compressed distribution.
        #
        # nixpkgs also wraps the binary with `--prefix LD_LIBRARY_PATH` so voice
        # mode can dlopen libasound. Every process Claude spawns (Bash tool, MCP
        # servers) inherits that, and its alsa-lib can need a newer glibc than
        # the rest of the system, breaking e.g. Playwright's Chromium. Drop the
        # wrapper line and put alsa-lib on the binary's search path instead.
        #
        # It has to be DT_RPATH, not the DT_RUNPATH autoPatchelf writes: the
        # libasound user is the embedded audio-capture.node addon, which links
        # it directly, and glibc only consults the executable's DT_RPATH (never
        # its DT_RUNPATH) when resolving a dlopened library's dependencies.
        #
        # Patch by hand with patchelf >= 0.18 and --no-sort instead of using
        # autoPatchelf: growing .dynstr any other way relocates the Bun
        # standalone sections and the binary segfaults on start.
        installPhase = final.lib.pipe old.installPhase [
          (builtins.replaceStrings
            [ "unzstd -q $src -o $out/bin/claude" ]
            [
              "install -m755 $src $out/bin/claude"
            ]
          )
          (final.lib.splitString "\n")
          (builtins.filter (line: !(final.lib.hasInfix "LD_LIBRARY_PATH" line)))
          (final.lib.concatStringsSep "\n")
        ];
        dontAutoPatchelf = true;
        nativeBuildInputs =
          old.nativeBuildInputs
          ++ final.lib.optionals final.stdenv.hostPlatform.isLinux [ final.patchelfUnstable ];
        postFixup =
          (old.postFixup or "")
          + final.lib.optionalString final.stdenv.hostPlatform.isLinux ''
            patchelf --no-sort \
              --set-interpreter ${final.stdenv.cc.bintools.dynamicLinker} \
              --force-rpath --set-rpath ${final.lib.makeLibraryPath [ final.alsa-lib ]} \
              $out/bin/.claude-wrapped
          '';
      }
    );
  })
]
