{ pkgs, ... }:

{
  hardware.fw-fanctrl = {
    enable = true;
    disableBatteryTempCheck = true;
    settings.defaultStrategy = "laziest";  # (0% floor, 40 s moving average)
  };

  environment.systemPackages = with pkgs; [ framework-tool-tui fw-ectool ];
}
