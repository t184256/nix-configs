{ pkgs, config, ... }:

{
  imports = [ config/no-graphics.nix ];

  programs.password-store = {
    enable = true;
    package = if config.system.noGraphics
      then pkgs.pass.override {
        x11Support = false;
        waylandSupport = false;
        dmenuSupport = false;
      }
      else pkgs.pass-wayland;
    settings.PASSWORD_STORE_DIR = "${config.xdg.dataHome}/password-store";
  };

  programs.gpg.enable = true;
  programs.gpg.publicKeys = [ { source = ../misc/pubkeys/pgp; trust = 5; } ];
  programs.gpg.scdaemonSettings = {
      disable-ccid = true;
      pcsc-shared = true;
  };

  services.gpg-agent = {
    enable = true;
    enableSshSupport = true;
    sshKeys = [ "208CCF6C1601D1351502A91D919D98C48CB12B6D" ];
    pinentry.package =
      if config.system.noGraphics
      then pkgs.pinentry-tty
      else pkgs.pinentry-gnome3;
    noAllowExternalCache = true;
  };

  # home-manager's activation runs `gpg --import` way too early,
  # spawns its own agent and breaks everything, including SSH auth
  # start the real agent eagerly and order it before the activation
  systemd.user.sockets.gpg-agent.Unit.After = [ "gpg-agent-ssh.socket" ];
  systemd.user.services.gpg-agent = {
    Unit.Before = [ "home-manager.service" ];
    Install.WantedBy = [ "default.target" ];
  };
  programs.gpg.settings."no-autostart" = true;  # systemd should handle it
}
