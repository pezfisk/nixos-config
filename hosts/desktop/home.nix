{ config, pkgs, ... }:

{
  home.username = "marc";
  home.homeDirectory = "/home/marc";

  home.file.".config/hypr".source = ../../dotfiles/hypr;
  home.file.".config/wofi".source = ../../dotfiles/wofi;
  home.file.".config/kitty".source = ../../dotfiles/kitty;
  # home.file.".config/easyeffects".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}nixos/dotfiles/easyeffects";
  home.file.".config/helix".source = ../../dotfiles/helix;
  home.file.".config/waybar".source = ../../dotfiles/waybar;
  home.file.".config/niri".source = ../../dotfiles/niri;
  home.file.".config/alacritty/alacritty.toml".source = ../../dotfiles/alacritty/alacritty.toml;

  home.file.".config/fish/config.fish".source = ../../dotfiles/fish/config.fish;
  home.file.".config/fish/functions".source = ../../dotfiles/fish/functions;

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    enableFishIntegration = true;
  };

  dconf.settings = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
    };
    "org/virt-manager/virt-manager/connections" = {
      autoconnect = [ "qemu:///system" ];
      uris = [ "qemu:///system" ];
    };
  };

  xdg.configFile."openvr/openvr.vrpath".text = ''
    {
      "config" : [ "${config.home.homeDirectory}/.local/share/Steam/config" ],
      "external_drivers" : null,
      "jsonid" : "vrpathreg",
      "log" : [ "${config.home.homeDirectory}/.local/share/Steam/logs" ],
      "runtime" : [ "${pkgs.opencomposite}/lib/opencomposite" ],
      "version" : 1
    }
  '';

  gtk.enable = true;

  home.pointerCursor = {
    name = "phinger-cursors-dark";
    package = pkgs.phinger-cursors;
    size = 32;
    gtk.enable = true;
  };

  home.stateVersion = "25.11";
}
