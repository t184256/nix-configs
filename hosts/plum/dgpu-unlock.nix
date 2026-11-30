{ config, lib, pkgs, ... }:

# https://github.com/Zagitta/gpu-unlock
# Ampere GeForce runs BF16/FP16 tensor-core math
# with FP32 accumulation at half rate; this module lifts that.
# Loaded in the initrd, before the NVIDIA driver binds the cards.

{
  hardware.firmware = [ config.boot.kernelPackages.gpu-unlock.firmware ];
  boot = {
    extraModulePackages = [ config.boot.kernelPackages.gpu-unlock ];
    initrd.availableKernelModules = [ "gpu_unlock" ];
    kernelParams = [ "gpu_unlock.targets=all" ];

    initrd.systemd.services.dgpu-unlock = {
      description = "Unlock NVIDIA GPU tensor core throughput";
      wantedBy = [ "sysinit.target" ];
      before = [
        "sysinit.target"
        "systemd-modules-load.service"
        "systemd-udevd.service"
        "systemd-udev-trigger.service"
      ];
      unitConfig.DefaultDependencies = false;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${pkgs.kmod}/bin/modprobe gpu_unlock";
      };
    };
  };
}
