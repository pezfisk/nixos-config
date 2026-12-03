{ lib
, stdenv
, fetchurl
}:

# Easy Anti-Cheat Linux v2 service + self-installer. Epic ships one binary that
# is both: without EAC_MODE_SERVICE it installs/verifies the service, run by
# systemd through the '@easyanticheat_eos' socket it is the anti-cheat itself.
#
# Keep this file byte-for-byte as Epic ships it: the binary carries an appended
# code signature and the game reads the installed copy's version (and possibly
# verifies that signature). It is linked against the usual /lib64 loader and
# libsystemd, so it runs through nix-ld on NixOS; the module sets that up for
# the systemd service and for the /usr/local/bin copy the game checks.
stdenv.mkDerivation (finalAttrs: {
  pname = "easyanticheat-eos";
  version = "0.1.7";

  src = fetchurl {
    url = "https://modules-cdn.eac-prod.on.epicgames.com/service/linux_x64/easyanticheat_eos_setup";
    hash = "sha256-98oWSxibiBl+2KcEG65UMQ9R2FntJoU8g3A+G+jUWAw=";
  };

  dontUnpack = true;
  dontBuild = true;
  dontPatchELF = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 $src $out/bin/easyanticheat_eos
    ln -s easyanticheat_eos $out/bin/easyanticheat_eos_setup

    runHook postInstall
  '';

  meta = {
    description = "Easy Anti-Cheat Linux v2 service and installer";
    homepage = "https://easy.ac";
    license = lib.licenses.unfreeRedistributable;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "easyanticheat_eos";
  };
})
