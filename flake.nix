{
  description = "Nixos config flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-flatpak.url = "github:gmodena/nix-flatpak?ref=latest";

    affinity-nix.url = "github:mrshmllow/affinity-nix";

    helium = {
      url = "github:AlvaroParker/helium-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.1.0";

      inputs.nixpkgs.follows = "nixpkgs";
    };

    eacnix = {
      url = "github:samos667/eacnix";

      inputs.nixpkgs.follows = "nixpkgs";
      inputs.lanzaboote.follows = "lanzaboote";
    };

    bootvine = {
      url = "git+https://codeberg.org/wvhulle/bootvine";

      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self
    , nixpkgs
    , home-manager
    , nix-flatpak
    , affinity-nix
    , lanzaboote
    , eacnix
    , bootvine
    , ...
    } @ inputs:
    let
      system = "x86_64-linux";
      #      pkgs = nixpkgs.legacyPackages.$(system);
    in
    {
      packages.${system} = {
        meshroom = nixpkgs.legacyPackages.${system}.callPackage ./pkgs/meshroom { };
      };

      nixosConfigurations = {
        default = nixpkgs.lib.nixosSystem {
          specialArgs = { inherit inputs; };
          modules = [
            ./hosts/default/configuration.nix
            ./modules/auto-update.nix
          ];
        };

        desktop = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            nix-flatpak.nixosModules.nix-flatpak
            lanzaboote.nixosModules.lanzaboote
            eacnix.nixosModules.default
            bootvine.nixosModules.default
            ./hosts/desktop/configuration.nix
          ];
        };

        vm = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            ./hosts/vm/configuration.nix
          ];
        };

        rpi4 = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            ./hosts/rpi4/configuration.nix
          ];
        };

        iso = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-graphical-gnome.nix"
            ./hosts/iso/configuration.nix
          ];
        };
      };

      homeConfigurations = {
        default = home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs { inherit system; };
          modules = [
            ./hosts/default/home.nix
          ];
        };

        vm = home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs { inherit system; };
          modules = [
            ./hosts/vm/home.nix
          ];
        };
      };
    };
}
