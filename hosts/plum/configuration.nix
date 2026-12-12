{ inputs, lib, pkgs, ... }:

{
  networking.hostName = "plum";

  imports = [
    ../../nixos/profiles/2024.nix
    ./disko.nix
    "${inputs.nixos-hardware}/common/cpu/amd"
    "${inputs.nixos-hardware}/common/gpu/nvidia"
    ./hardware.nix
    ./trackball.nix
    ./egpu.nix
    ./prefer-igpu.nix
    ./dgpu-unlock.nix
    ./network.nix
    ../../nixos/services/nebula ../../nixos/services/nebula/2024.nix
    ../../nixos/services/nps.nix
    ../../nixos/services/syncthing.nix
    #../../nixos/services/whisper-cpp-cuda.nix
    ./apollo.nix
    ./bench-llm.nix
    ./llama-cpp-mini.nix
    #./clevis.nix
    #./clevis-highlevel.nix
    ./cooling/arctic-fan-controller.nix
    ./cooling/lact.nix
    ./cooling/fancontrol.nix
    ./cooling/measurement/calibrate-fancontroller.nix
    ./cooling/fanlistener.nix
    ./cooling/temps.nix
    #./safe-reboot.nix
    #./sglang
    ./paseo.nix
    #./vllm  # kept for rollback, see hosts/plum/qengine (comment-out, not removal)
    ./qengine
  ];

  hardware.rasdaemon.enable = true;

  nixpkgs.config.allowUnfreePredicate = pkg:
    lib.hasPrefix "nvidia" (lib.getName pkg) ||
    lib.hasPrefix "cuda" (lib.getName pkg) ||
    lib.hasPrefix "gpu-unlock-firmware" (lib.getName pkg);
  # scripts.nix:1202 in nixpkgs compares pythonPackages != pkgs.pypy2Packages,
  # which forces pypy2Packages evaluation. sigh.
  nixpkgs.config.permittedInsecurePackages =
    [
      "pypy2.7-setuptools-44.0.0"
      "pypy2.7-pip-20.3.4"
    ];

  hardware.nvidia.open = true;

  hardware.sensor.hddtemp = {
    enable = true;
    drives = [ "/dev/sda" "/dev/sdb" ];
    extraArgs = [ "--listen=127.0.0.1" ];
    dbEntries = [ ''"ST500LM021" 194 C "Seagate Laptop Thin 500GB"'' ];
  };

  zramSwap = { enable = false; };  # don't bother with zramSwap

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.memtest86.enable = true;

  boot.initrd.systemd.network.enable = true;

  home-manager.users.monk.home.stateVersion = "25.11";
  system.stateVersion = "25.11";

  services.syncthing = { user = "monk"; group = "users"; };

  systemd.tpm2.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  systemd.sleep.settings.Sleep.AllowSuspend = false;
  services.displayManager.gdm.autoSuspend = false;

  system.role = {
    deployer.enable = true;
    desktop.enable = true;
    fedora-packager.enable = true;
    fedora-packager.fasUser = "asosedkin";
    physical.enable = true;
    yubikey.enable = true;

    virtualizer.enable = true;
    virtualizer.storageLocation = "persist";
  };

  home-manager.users.monk.roles.slop = true;
  home-manager.users.monk.roles.mua = true;
  home-manager.users.monk.neovim.fat = true;
  home-manager.users.monk.language-support = [
    "nix" "bash" "c" "prose" "python" "rust" "typst" "yaml"
  ];

  home-manager.users.monk.dconf.settings = {
    "org/gnome/desktop/session" = {
      idle-delay = inputs.home-manager.lib.hm.gvariant.mkUint32 300;  # 5 min
    };
    "org/gnome/desktop/screensaver" = {
      lock-enabled = true;
      lock-delay = inputs.home-manager.lib.hm.gvariant.mkUint32 600;  # +10 min
    };
  };

  environment.persistence."/mnt/persist" = {
    directories = [
      "/var/lib/alsa"
      "/var/lib/bluetooth"
      "/var/lib/boltd"
      "/var/lib/rasdaemon"
      "/var/lib/systemd"
      "/var/lib/upower"
    ];
    users.monk = {
      directories = [
        ".mozilla"
        ".cache/mozilla/firefox"
        ".config/gh"
        ".config/mozilla/firefox"
        ".local/share/password-store"
      ];
    };
  };

  home-manager.users.monk.home.file."code".source =
    pkgs.runCommandLocal "code" {} "ln -s /mnt/storage/sync/code $out";
  home-manager.users.monk.home.file."notes".source =
    pkgs.runCommandLocal "notes" {} "ln -s /mnt/storage/sync/notes $out";
  home-manager.users.monk.home.file."work".source =
    pkgs.runCommandLocal "work" {} "ln -s /mnt/storage/sync/work $out";

  networking.firewall.allowedTCPPorts = [
    8787 # slopfest pi bridge
    9988 # ctl
  ];

  home-manager.users.monk.nix-search-tv.enable = true;

  environment.systemPackages = with pkgs; [
    amdgpu_top
  ];
}
