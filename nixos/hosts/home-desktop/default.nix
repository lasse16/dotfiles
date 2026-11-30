# home-desktop: Windows desktop running NixOS-WSL.
# Shared settings live in ../../common.nix; only WSL-specific config goes here.
# NixOS-WSL options: https://github.com/nix-community/NixOS-WSL
{
  pkgs,
  pkgs-neovim,
  nixos-wsl,
  ...
}: {
  imports = [nixos-wsl.nixosModules.default];

  wsl.enable = true;
  wsl.defaultUser = "lasse";
  wsl.usbip.enable = true;

  users.users.lasse.packages = with pkgs; [
    pkgs-neovim.neovim
    starship
    eza
    fzf
    tmux
    direnv
    fd
    gh
    ripgrep
    git-trim
    just
    mdslw
  ];

  environment.systemPackages = [pkgs.wslu];
}
