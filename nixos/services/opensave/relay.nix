{ pkgs, ... }:

{
  users = {
    users.opensave = {
      isSystemUser = true;
      group = "opensave";
    };
    groups.opensave = {};
  };

  systemd.services.opensave-relay = {
    description = "OpenSave WAN relay";
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      User = "opensave";
      Group = "opensave";
      ExecStart = "${pkgs.opensave-relay}/bin/opensave-relay";
      # The patch makes the relay find this credential itself via
      # $CREDENTIALS_DIRECTORY, so no wrapper or Environment= path.
      LoadCredential = [ "room:/mnt/secrets/opensave-room" ];
      Restart = "on-failure";
    };
  };

  services.nginx.virtualHosts."saves.unboiled.info" = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:8386";
      proxyWebsockets = true;
    };
  };

  security.acme.certs."saves.unboiled.info".email = "monk@unboiled.info";
}
