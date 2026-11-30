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
    extraGroups = [
      "wheel"
      "podman"
    ];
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
}
