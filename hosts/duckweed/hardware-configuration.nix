{ modulesPath, ... }:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];
  boot.initrd.kernelModules = [ "nvme" ];

  fileSystems."/" = {
    device = "none";
    fsType = "tmpfs";
    options = [ "defaults" "size=256M" "mode=755" ];
    neededForBoot = true;
  };
  fileSystems."/mnt/persist" = {
    device = "/dev/vda1";
    fsType = "ext4";
    neededForBoot = true;
  };
  swapDevices = [ { device = "/mnt/persist/swapfile"; size = 512; } ];

  fileSystems."/nix" = {
    device = "/mnt/persist/nix";
    fsType = "none";
    options = [ "bind" ];
  };
}
