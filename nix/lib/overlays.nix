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
        version = "2.1.358";
        baseUrl = "https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases";
        checksums = {
          "darwin-arm64" = "82c0947e258f28cc8531d6d37fb367f06f2731c9bc06368a54038250c34b8d89";
          "darwin-x64" = "eecc86ad5372e942031159798bd6a37d2652a57fc750fabde95469ee72310870";
          "linux-arm64" = "8e28298e689f84b8fbe66f09ecf9acade601a50383a2bf4631bb33dd1c21c401";
          "linux-x64" = "b4867406bbf4053e627d466a46dde08b509962e4f0cd240deefc08ed440617d5";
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
