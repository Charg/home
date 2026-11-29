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
  version = "0.1.22";
  checksums = {
    "x86_64-linux" = "3054ec3992ce80c5715d721caa9dcefa6056721d15dc113f4750afce763ba5df";
    "aarch64-linux" = "98757985245d45f8d73dd85e68b139b7f167c28488bb89edd9834c3f5a5cf4cf";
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
