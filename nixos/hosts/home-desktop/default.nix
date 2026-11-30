# home-desktop: Windows desktop running NixOS-WSL.
# Shared settings live in ../../common.nix; only WSL-specific config goes here.
# NixOS-WSL options: https://github.com/nix-community/NixOS-WSL
{
  pkgs,
  pkgs-neovim,
  nixos-wsl,
  lib,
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

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = lib.mkDefault "23.11"; # Did you read the comment?
}
