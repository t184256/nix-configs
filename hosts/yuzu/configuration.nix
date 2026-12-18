{ pkgs, inputs, ... }:

{
  networking.hostName = "yuzu";

  imports = [
    ../../nixos/profiles/2024.nix
    ./disko.nix
    "${inputs.nixos-hardware}/framework/desktop/amd-ai-max-300-series"
    ./hardware.nix
    ./network.nix
    ./performance.nix
    ./cooling.nix
    #./apollo.nix
    ../../nixos/services/nebula ../../nixos/services/nebula/2024.nix
    ../../nixos/services/nps.nix  # rather condition on interactive or something
    ./gufo.nix
    ./image-gufo.nix
  ];

  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernelParams = [
    "amd_iommu=off"  # kills VFIO for speed
    # 192 GiB - 16 GiB = 176 GiB
    "amd.gttsize=180224"  # MiB
    "amdttm.pages_limit=46137344"  # 4k unit size
    "amdttm.page_pool_size=46137344"
    "ttm.pages_limit=46137344"
    "ttm.page_pool_size=46137344"
  ];

  zramSwap.memoryMax = 8 * 1024 * 1024 * 1024;  # zram ain't workload-friendly

  hardware.graphics.enable = true;
  hardware.wirelessRegulatoryDatabase = true;
  environment.systemPackages = with pkgs; [
    rocmPackages.amdsmi
    rocmPackages.rocminfo
    rocmPackages.rocm-smi
    amdgpu_top
    amdtop
    radeontop
  ];

  system.role = {
    desktop.enable = true;
    physical.enable = true;
  };

  system.stateVersion = "27.05";
  home-manager.users.monk.home.stateVersion = "27.05";

  home-manager.users.monk.neovim.fat = true;
  home-manager.users.monk.language-support = [
    "nix" "bash" "prose" "python" "typst" "yaml"
  ];

  home-manager.users.monk.home.sessionVariables.SSH_AUTH_SOCK =
    "/run/user/1000/gnupg/S.gpg-agent.ssh";

  services.displayManager.autoLogin = { enable = false; user = "monk"; };

  programs.nix-ld.enable = true;

  boot.initrd.systemd.network.enable = true;  # see network.nix
  boot.initrd.clevisLuksAskpass.enable = true;
  boot.initrd.systemd.storePaths = [
    # nixpkgs issue, hash mismatch due to wrong instance included
    "${pkgs.systemd}/lib/systemd/systemd-reply-password"
  ];

  systemd.sleep.settings.Sleep.AllowSuspend = false;
  services.displayManager.gdm.autoSuspend = false;

  system.role.virtualizer.enable = true;
  system.role.virtualizer.storageLocation = "storage";
}
