_:

{
  networking.hostName = "sloe";

  imports = [
    ../../nixos/profiles/2024.nix
    ./disko.nix
    ./hardware.nix
    ./network.nix
    ../../nixos/services/dns.nix
    ../../nixos/services/garage.nix
    ../../nixos/services/git.nix
    ../../nixos/services/mail.nix
    ../../nixos/services/nebula ../../nixos/services/nebula/2024.nix
    ../../nixos/services/searxng.nix
    ../../nixos/services/short.nix
    ../../nixos/services/syncthing.nix
    ../../nixos/services/www-bare.nix
    ../../nixos/services/xmpp.nix
  ];

  boot.loader.grub.enable = true;  # sigh

  nixpkgs.flake.setNixPath = false;  # save disk space
  nixpkgs.flake.setFlakeRegistry = false;  # save disk space

  system.noGraphics = true;
  home-manager.users.monk.system.noGraphics = true;

  home-manager.users.monk.home.stateVersion = "24.05";
  system.stateVersion = "24.05";
}
