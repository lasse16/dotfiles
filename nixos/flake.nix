{
  description = "My NixOS-WSL setup";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-25.11";
    nixpkgs-neovim.url = "github:nixos/nixpkgs/4a29d733e8a7d5b824c3d8c958a946a9867b3eb2"; # v 0.12.2
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    nixpkgs-neovim,
    nixos-wsl,
  }: let
    system = "x86_64-linux";
    pkgs = import nixpkgs {inherit system;};
    pkgs-neovim = import nixpkgs-neovim {inherit system;};

    # Every directory under ./hosts containing a default.nix is a host;
    # the directory name becomes both the flake attribute and the hostname.
    hosts = builtins.filter (name: builtins.pathExists ./hosts/${name}/default.nix) (
      builtins.attrNames (builtins.readDir ./hosts)
    );
  in {
    overlays.default = import ./overlays;

    nixosConfigurations = nixpkgs.lib.genAttrs hosts (
      name:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {inherit system pkgs-neovim nixos-wsl;};

          modules = [
            ./hosts/${name}/default.nix
            {
              networking.hostName = name;
              nixpkgs.overlays = [self.overlays.default];
            }
          ];
        }
    );
  };
}
