{
  lib,
  stdenvNoCC,
  fetchurl,
  versionCheckHook,
}:

# Upstream's statically linked release build. Being static, `hc machine add`
# can copy this binary as-is to another machine with the same OS and CPU.
# To refresh: curl -fsSL https://releases.herdr.dev/core/latest.json
# and update `version`/`checksums` below to match.
let
  version = "0.1.23";
  checksums = {
    "x86_64-linux" = "c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d";
    "aarch64-linux" = "7ea2d4a3ed1d5b8b93331f72666aabf6e219dc73c1791a84ab4ff4a6ef93483d";
  };
  inherit (stdenvNoCC.hostPlatform) system;
  target = "linux-${stdenvNoCC.hostPlatform.parsed.cpu.name}";
in
stdenvNoCC.mkDerivation {
  pname = "herdr-core";
  inherit version;

  src = fetchurl {
    url = "https://releases.herdr.dev/core/${version}/herdr-core-${target}.tar.gz";
    sha256 = checksums.${system};
  };

  sourceRoot = ".";

  # hc tells builds apart by their GNU build id; leave the binary untouched.
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 herdr-core -t $out/bin
    ln -s herdr-core $out/bin/hc
    install -Dm644 LICENSE THIRD-PARTY-NOTICES -t $out/share/licenses/herdr-core
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Persistent terminal and coding agent backend for Herdr";
    homepage = "https://github.com/herdrdev/herdr-core";
    license = with lib.licenses; [
      asl20
      mit
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames checksums;
    mainProgram = "hc";
  };
}
