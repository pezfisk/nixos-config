{ config, lib, pkgs, inputs, ... }:

{
  imports = [
    # Include the results of the hardware scan.
    ../../generic.nix
    ../../modules/eac-service.nix
    ./hardware-configuration.nix
    ./davinci.nix
    inputs.home-manager.nixosModules.home-manager
  ];

  nixpkgs.config.nvidia.acceptLicense = true;

  nixpkgs.overlays = [
    # inputs.affinity-nix.overlays.default
    (final: prev: {
      meshroom = final.callPackage ../../pkgs/meshroom { };

      # nixpkgs has 0.122.0, which predates the Linux Fortnite gate.
      epic-games-launcher = final.callPackage ../../pkgs/epic-games-launcher { };

      # dwarfs 0.15.8's dwarfsextract_format_test aborts on the read-only
      # libarchive formats (pwb/raw/xar) with libarchive 3.8.10, failing the
      # whole build. Skip just that suite instead of all 3670 tests (the check
      # inputs are also needed at configure time for the bundled ricepp).
      dwarfs = prev.dwarfs.overrideAttrs (_: {
        checkPhase = ''
          runHook preCheck
          ctest --output-on-failure -j$NIX_BUILD_CORES -E 'dwarfsextract_format_test'
          runHook postCheck
        '';
      });

      # Upstream nixpkgs already has the makeWrapperArgs fix, but gearlever is
      # built from `prev` and would therefore embed the unoverridden dwarfs in
      # its PATH. Rebuild the wrapper against `final` so the checks-disabled
      # dwarfs above is the one that ends up in the closure.
      gearlever = prev.gearlever.overrideAttrs (_: {
        makeWrapperArgs = [
          "--prefix"
          "PATH"
          ":"
          (final.lib.makeBinPath (with final; [
            file
            _7zz
            which
            appimage-run
            desktop-file-utils
            gtk4.dev
            bintools
            libnotify
            dwarfs
            squashfs-tools
          ]))
        ];
        preFixup = ''
          makeWrapperArgs+=("''${gappsWrapperArgs[@]}")
        '';
      });
    })
  ];

  services.xserver.desktopManager.xfce.enable = lib.mkForce false;
  services.xserver.enable = lib.mkForce false;

  boot = {
    kernelPackages = pkgs.linuxPackages_xanmod_latest;
    kernelModules = [ "ntsync" "nvidia-uvm" ];
    kernelParams = [
      "nvidia-drm.modeset=1"
      "nvidia-drm.fbdev=1"
      "processor.max_cstate=1"
    ];

    #loader.systemd-boot.enable = lib.mkForce false;

    #lanzaboote = {
    #  enable = true;
    #  pkiBundle = "/var/lib/sbctl";
    #:};
  };

  # EAC Linux v2 compliant boot path: NixOS userspace on Bazzite's signed
  # kernel, booted through Fedora's signed shim + grub as a separate firmware
  # entry ("NixOS EAC"). The normal NixOS entry is unchanged.
  eacnix = {
    enable = true;
    vendor = "bazzite";

    # nixpkgs removed services.scx in favour of services.scx-loader, but
    # eacnix's default for kconfigServices still reads the removed option
    # (upstream bug, still present on main). Defining the option here keeps
    # that default from being evaluated; mirror the old behaviour for the
    # new option.
    kconfigServices = lib.optionals config.services.scx-loader.enable [ "scx_loader" ];

    # RTX 2060 SUPER is Turing, so use Universal Blue's signed open NVIDIA
    # modules (615 branch) on the eac path. This leaves eacnix.bazzite.kernel
    # at "ogc", Bazzite's current kernel. The normal system keeps nixpkgs'
    # driver built against the xanmod kernel.
    nvidia = {
      enable = true;
      flavor = "open";
    };

    # Append "NixOS EAC" to BootOrder so it shows up in the firmware boot menu.
    boot.addToBootOrder = true;
  };

  # EAC's own checker looks for this literal on the kernel command line, not
  # just for the runtime sysctl value (which eacnix already sets). systemd
  # applies sysctl.* parameters from the command line at boot.
  specialisation.eac.configuration.boot.kernelParams = [
    "sysctl.kernel.kexec_load_disabled=1"
  ];

  # Easy Anti-Cheat Linux v2's userspace service. Fortnite's launcher checks
  # for it when a protected game starts; this provides the same socket/service
  # Epic's installer would, running Epic's binary through nix-ld on NixOS.
  services.easyanticheat = {
    enable = true;
    user = "marc";
  };

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
  };

  hardware = {
    graphics.enable = true;

    nvidia = {
      modesetting.enable = true;
      powerManagement.enable = false;
      open = true;
      nvidiaSettings = true;
      package = config.boot.kernelPackages.nvidiaPackages.latest;
    };

    nvidia-container-toolkit = {
      enable = true;
      mount-nvidia-executables = true;
    };

    opentabletdriver = {
      enable = true;
      daemon.enable = true;
    };

    bluetooth.enable = true;

    uinput.enable = true;
  };

  security = {
    sudo.enable = false;
    sudo-rs = {
      enable = true;
      execWheelOnly = true;
      wheelNeedsPassword = true;
    };
  };

  services = {
    displayManager.cosmic-greeter.enable = lib.mkForce false;

    openssh.enable = true;
    tailscale.enable = true;

    greetd = {
      enable = true;
      settings = {
        initial_session = {
          user = "marc";
          command = "niri-session";
        };
        default_session = {
          user = "marc";
          command = "niri-session";
        };
      };
    };

    xserver.videoDrivers = [ "nvidia" ];

    udev.extraRules = ''
      KERNEL=="ntsync", MODE="0644"
      KERNEL=="uinput", MODE="0660", GROUP="input", OPTIONS+="static_node=uinput"
    '';

    ananicy = {
      enable = true;
      package = pkgs.ananicy-cpp;
      rulesProvider = pkgs.ananicy-rules-cachyos;
    };

    ratbagd.enable = true;

    flatpak = {
      update.auto = {
        enable = true;
        onCalendar = "weekly";
      };

      packages = [
        "app.zen_browser.zen"
        "dev.vencord.Vesktop"
        "org.gimp.GIMP"
        "com.usebottles.bottles"
        "org.kde.krita"
        "io.github.kolunmi.Bazaar"
        "fr.handbrake.ghb"
        "io.github.nozwock.Packet"
        "io.github.ryubing.Ryujinx"
        "io.missioncenter.MissionCenter"
        "org.freecad.FreeCAD"
        "com.github.tchx84.Flatseal"
        "dev.invrs.oxide"
        "io.github.dyegoaurelio.simple-wireplumber-gui"
        "com.orcaslicer.OrcaSlicer"
      ];
    };

    wivrn = {
      enable = true;
      openFirewall = true;
      autoStart = true;
      package = (pkgs.wivrn.override { cudaSupport = true; });
    };

    sunshine = {
      enable = true;
      autoStart = false;
      capSysAdmin = true;
      openFirewall = true;
    };

    avahi = {
      enable = true;
      publish = {
        enable = true;
        userServices = true;
      };
    };

    resolved = {
      enable = true;
      settings = {
        Resolve = {
          DNSSEC = "true";
          Domains = [ "~." ];
          FallbackDNS = [ "1.1.1.1" "1.0.0.1" ];
        };
      };
    };

    bootvine.enable = true;
  };

  virtualisation = {
    libvirtd.enable = true;
    spiceUSBRedirection.enable = true;
  };

  home-manager = {
    backupFileExtension = "bak";
    users.marc = import ./home.nix;
  };

  programs = {
    virt-manager.enable = true;
    gamemode.enable = true;
    coolercontrol.enable = true;
    steam.enable = true;
    nix-ld.enable = true;

    sway = {
      enable = true;
      wrapperFeatures.gtk = true;
      extraOptions = [
        "--unsupported-gpu"
      ];
    };

    niri = {
      enable = true;
      useNautilus = true;
    };

    gamescope = {
      enable = true;
      capSysNice = true;
    };

    nh = {
      enable = true;
      flake = "/home/marc/nixos";
      clean = {
        enable = true;
        dates = "weekly";
        extraArgs = "--keep 3 --optimise";
      };
    };

    appimage = {
      enable = true;
      binfmt = true;
    };
  };

  qt = {
    enable = true;
    style = "adwaita";
  };

  networking = {
    hostName = "nixos-desktop";

    hosts = {
      "0.0.0.0" = [ "paradise-s1.battleye.com" "test-s1.battleye.com" ];
    };

    firewall = {
      allowedTCPPorts = [ 22 9757 8006 8080 47984 47989 48010 ]; # 8080 = llama.cpp / LFM3 server
      allowedUDPPorts = [ 9 9757 47998 47999 48000 ];
    };
  };

  systemd.services.wol-enable = {
    description = "Enable Wake-on-LAN (magic packet) on enp39s0";
    after = [ "network-online.target" ];
    wantedBy = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.ethtool}/bin/ethtool -s enp39s0 wol g";
      RemainAfterExit = true;
    };
  };

  nix.settings = {
    substituters = [
      "https://cache.nixos.org"
      "https://nix-community.cachix.org"
      "https://hyprland.cachix.org"
      "https://cache.forall.systems"
      "https://cache.nixos-cuda.org"
    ];

    trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      "cache.forall.systems:5PmD7QO4MSF8YgyRZtkSGXRDo96H3bybIf2SsQh8ScI="
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };

  environment = {
    sessionVariables = {
      NIXOS_OZONE_WL = "1";
    };

    systemPackages = with pkgs; [
      # System packages
      ethtool
      kitty
      alacritty
      wofi
      waybar
      eza
      zoxide
      fzf
      ripgrep
      bat
      dust
      duf
      tldr
      overskride
      e2fsprogs
      btrfs-progs
      uutils-coreutils-noprefix
      distrobox
      docker-compose
      nvidia-docker
      sbctl

      # Hyprland stuff
      hyprpaper
      hyprpolkitagent

      # Other
      krita
      fastfetch
      nautilus
      godot
      onlyoffice-desktopeditors
      yt-dlp
      phinger-cursors
      mixxx
      thunderbird
      qbittorrent
      android-tools
      obs-studio
      gparted
      # pkgs.affinity-v3
      gearlever
      blender
      pkgs.meshroom
      inputs.helium.packages.${system}.default
      xwayland-satellite
      lmstudio
      ente-auth
      rustdesk-flutter
      upscaler
      uv
      bun
      python3
      (pkgs.llama-cpp.override { cudaSupport = true; })

      # Gaming
      epic-games-launcher
      wineWow64Packages.staging
      winetricks
      protonplus
      moonlight-qt
      sunshine
      prismlauncher
      heroic
      mangohud
      ryubing
      lsfg-vk
      lsfg-vk-ui
      zulu25
      discord
      goverlay
      eden

      # Easy Effects
      easyeffects
      lsp-plugins
      calf
      libebur128
      zam-plugins
      zita-convolver
      mda_lv2
      speexdsp
      soundtouch
      rnnoise
      deepfilternet
    ];
  };
}
