# Configuration shared by all hosts. Host-specific settings live in
# hosts/<name>/default.nix. Values a host may need to override use
# lib.mkDefault — a plain value in the host config wins automatically.
{
  lib,
  pkgs,
  ...
}: let
  user = "lasse";
in {
  users.users.${user} = {
    isNormalUser = lib.mkDefault true;
    extraGroups = ["wheel" "podman"];
  };

  time = {
    timeZone = lib.mkDefault "Europe/Berlin";
    hardwareClockInLocalTime = lib.mkDefault true;
  };

  environment.systemPackages = [pkgs.git];

  services.openssh.enable = true;

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
  };

  programs = {
    ssh.startAgent = true;
    gnupg.agent = {
      enable = true;
      settings = {
        default-cache-ttl = 28800;
        max-cache-ttl = 28800;
      };
    };
  };

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = lib.mkDefault "23.11"; # Did you read the comment?
}
