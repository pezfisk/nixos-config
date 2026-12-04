{ config, pkgs, ... }:

{

  users.users.marc = {
    isNormalUser = true;
    uid = 1000;
    shell = pkgs.fish;
    extraGroups = [ "networkmanager" "wheel" "libvirtd" "video" "input" "uinput" ];
  };
}
