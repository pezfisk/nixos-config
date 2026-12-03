{
  lib
, stdenv
, fetchurl
, buildFHSEnv
, libsForQt5
, krb5
, e2fsprogs
, libGL
, at-spi2-atk
, pango
, gdk-pixbuf
, libpulseaudio
, speechd
, gtk3
, unixodbc
, postgresql
, zlib
, glib
, libpng
}:

let
  version = "2023.3.0";

  meshroom-unwrapped = stdenv.mkDerivation {
    pname = "meshroom-unwrapped";
    inherit version;

    src = fetchurl {
      url = "https://github.com/alicevision/Meshroom/releases/download/v${version}/Meshroom-${version}-linux.tar.gz";
      hash = "sha256-krgSRjVt8/036gjh0JUZOSiXqqcwhD65/UvQWCkW05E=";
    };

    sourceRoot = ".";

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin
      cp -r Meshroom-${version}/* $out/bin/
      # The bundled shared libraries are shipped with the executable bit set,
      # which causes Qt's wrapQtAppsHook to replace them with shell wrappers.
      # We do not use wrapQtAppsHook (to avoid mixing the bundled Qt 5.15.2
      # libraries with nixpkgs' Qt 5.15.x libraries), but keep the libraries
      # non-executable for safety.
      find $out/bin -type f \( -name '*.so*' -o -name '*.abi3.so' \) -exec chmod -x {} + 2>/dev/null || true
      runHook postInstall
    '';

    meta = with lib; {
      homepage = "https://alicevision.org/#meshroom";
      description = "Meshroom";
      platforms = platforms.linux;
    };
  };
in
buildFHSEnv {
  name = "meshroom";

  targetPkgs = pkgs: with pkgs; [
    krb5.lib
    e2fsprogs
    libGL
    at-spi2-atk
    pango
    gdk-pixbuf
    libpulseaudio

    # Qt5 libraries (replacing the removed libsForQt5.full)
    libsForQt5.qtbase
    libsForQt5.qtcharts
    libsForQt5.qtconnectivity
    libsForQt5.qtdeclarative
    libsForQt5.qtgamepad
    libsForQt5.qtgraphicaleffects
    libsForQt5.qtimageformats
    libsForQt5.qtlocation
    libsForQt5.qtmultimedia
    libsForQt5.qtnetworkauth
    libsForQt5.qtquickcontrols
    libsForQt5.qtquickcontrols2
    libsForQt5.qtscript
    libsForQt5.qtscxml
    libsForQt5.qtsensors
    libsForQt5.qtserialbus
    libsForQt5.qtserialport
    libsForQt5.qtspeech
    libsForQt5.qtsvg
    libsForQt5.qttools
    libsForQt5.qtvirtualkeyboard
    libsForQt5.qtwayland
    libsForQt5.qtwebchannel
    libsForQt5.qtwebsockets
    libsForQt5.qtx11extras
    libsForQt5.qtxmlpatterns

    speechd
    gtk3
    unixodbc
    postgresql.lib
    zlib
    glib
    libpng
    stdenv.cc.cc.lib
    meshroom-unwrapped
  ];

  profile = ''
    export LD_LIBRARY_PATH="${meshroom-unwrapped}/bin/lib/PySide2:${meshroom-unwrapped}/bin/lib:/usr/lib64:/usr/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export QT_PLUGIN_PATH="${meshroom-unwrapped}/bin/lib/PySide2/Qt/plugins''${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
    export QML2_IMPORT_PATH="${meshroom-unwrapped}/bin/lib/PySide2/Qt/qml''${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}"
    export QT_QPA_PLATFORM_PLUGIN_PATH="${meshroom-unwrapped}/bin/lib/PySide2/Qt/plugins/platforms''${QT_QPA_PLATFORM_PLUGIN_PATH:+:$QT_QPA_PLATFORM_PLUGIN_PATH}"
  '';

  runScript = "${meshroom-unwrapped}/bin/Meshroom";
}
