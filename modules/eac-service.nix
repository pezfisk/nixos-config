{ config
, lib
, pkgs
, ...
}:

let
  cfg = config.services.easyanticheat;
  eac = pkgs.callPackage ../pkgs/easyanticheat-eos { };
  uid = toString config.users.users.${cfg.user}.uid;
in
{
  options.services.easyanticheat = {
    enable = lib.mkEnableOption "the Easy Anti-Cheat Linux v2 service";

    user = lib.mkOption {
      type = lib.types.str;
      default = "marc";
      description = "User authorized to talk to the Easy Anti-Cheat service.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ eac ];

    # The binary is Epic's, unmodified, and expects the Fedora/Ubuntu loader and
    # libsystemd. nix-ld supplies both; its default library set already has
    # systemd, so the service and the game can run the official binary.
    programs.nix-ld.enable = true;

    # The game's EAC setup reads the version of this file before letting a
    # protected game launch. Keep an unmodified copy at the path Epic's own
    # installer uses; EAC may replace it when it updates itself (tmpfiles only
    # copies when the file is missing). The state below is what
    # `easyanticheat_eos_setup install standalone --uid=...` writes: installed
    # for every game, and the configured user authorized.
    systemd.tmpfiles.rules = [
      "d /usr/local/bin 0755 root root -"
      "C /usr/local/bin/easyanticheat_eos 0755 root root - ${eac}/bin/easyanticheat_eos"
      "d /var/lib/easyanticheat_eos 0755 root root -"
      "f /var/lib/easyanticheat_eos/state 0644 root root - ProductId=standalone;"
      "d /var/lib/easyanticheat_eos/authorizedusers 0755 root root -"
      "f /var/lib/easyanticheat_eos/authorizedusers/${uid} 0644 root root -"
    ];

    # Same interface as Epic's units: the game connects to the abstract Unix
    # socket and systemd starts the service for as long as it is needed.
    systemd.sockets.easyanticheat_eos = {
      description = "Easy Anti-Cheat (Epic Online Services) - starts the anti-cheat service when a protected game launches";
      documentation = [ "https://easy.ac" ];
      wantedBy = [ "sockets.target" ];
      socketConfig.ListenSequentialPacket = "@easyanticheat_eos";
    };

    systemd.services.easyanticheat_eos = {
      description = "Easy Anti-Cheat (Epic Online Services)";
      documentation = [ "https://easy.ac" ];
      requires = [ "easyanticheat_eos.socket" ];
      unitConfig = {
        StartLimitIntervalSec = 10;
        StartLimitBurst = 20;
      };
      serviceConfig = {
        ExecStart = "/usr/local/bin/easyanticheat_eos";
        Type = "notify";
        NotifyAccess = "main";
        TimeoutStartSec = 10;
        Environment = [
          "EAC_MODE_SERVICE=1"
          "NIX_LD=${config.environment.sessionVariables.NIX_LD}"
          "NIX_LD_LIBRARY_PATH=${config.environment.sessionVariables.NIX_LD_LIBRARY_PATH}"
        ];
      };
    };
  };
}
