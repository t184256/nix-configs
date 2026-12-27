{ pkgs, lib, inputs, ... }:

let
  cred = "config:/mnt/storage/secrets/yousable";
  svcExtra = unit: {
    environment.YOUSABLE_CONFIG =
      lib.mkForce "/run/credentials/${unit}/config";
    serviceConfig = { Type = "exec"; LoadCredential = cred; };
    wantedBy = [ "mnt-storage.target" ];
    partOf = [ "mnt-storage.target" ];
    requires = [ "podman-bgutil-provider.service" ];
  };
  svcList = [
    "yousable-crawler.service"
    "yousable-downloader.service"
    "yousable-server.service"
  ];
in
{
  nixpkgs.overlays = [
    (import ../../overlays/yt-dlp.nix)
    inputs.yousable.overlays.yousable
  ];
  services.yousable = {
    enable = true;
    package = pkgs.python3Packages.yousable;  # with overlays applied
    configFile = "/run/credentials/yousable-server.service/config";  # HACK!
    server = {
      address = "127.0.0.1";
      port = 9696;
    };
  };
  systemd.services = {
    yousable-crawler = svcExtra "yousable-crawler.service";
    yousable-downloader = svcExtra "yousable-downloader.service";
    yousable-server = svcExtra "yousable-server.service";

    yousable-preconfigure = {
      requires = [ "mnt-storage.mount" ];
      after = [ "mnt-storage.mount" ];
      partOf = [ "mnt-storage.target" ];
      requiredBy = svcList;
      before = svcList;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      path = with pkgs; [ coreutils acl btrfs-progs e2fsprogs util-linux ];
      script = ''
        set -Eeuxo pipefail; shopt -s inherit_errexit
        mountpoint -q /mnt/storage
        if [[ ! -e "/mnt/storage/services/yousable" ]]; then
          btrfs subvol create "/mnt/storage/services/yousable"
          chown yousable:yousable "/mnt/storage/services/yousable"
          chattr +C "/mnt/storage/services/yousable"
        fi
        setfacl -m user:yousable:r-x /mnt/storage/sync
        setfacl -R -m user:yousable:rwx /mnt/storage/sync/livestreams
      '';
    };
  };

  services.nginx = {
    enable = true;
    appendHttpConfig = ''
        sendfile_max_chunk 512k;
    '';
    virtualHosts."yousable.unboiled.info" = {
      enableACME = true;
      forceSSL = true;
      locations."/".proxyPass = "http://127.0.0.1:9696";
      extraConfig = ''
        gzip off;
        gzip_proxied off;
        proxy_cache off;
        proxy_buffering off;
      '';
      locations."/out".root = "/mnt/storage/services/yousable";
      locations."/out".extraConfig = ''
        autoindex off;
        internal;
      '';
    };
  };

  virtualisation.oci-containers.containers =
    let
      ver = pkgs.python3Packages.bgutil-ytdlp-pot-provider.version;
    in
  {
    bgutil-provider = {
      image = "docker.io/brainicism/bgutil-ytdlp-pot-provider:${ver}-deno";
      ports = ["127.0.0.1:4416:4416"];  # only listens on 4
      environment.DEBUG = "socks-proxy-agent,proxy-agent";
    };
  };
  services.xinetd.enable = true;
  services.xinetd.services = [{
      name = "ipv6ize-pot-provider"; unlisted = true; port = 4416;
      server = "/usr/bin/env";  # must be something executable
      extraConfig = ''
        redirect = 127.0.0.1 4416
        bind = ::1
      '';
  }];
  environment.persistence."/mnt/persist" = {
    directories = [
      "/var/lib/containers"
    ];
  };
}
