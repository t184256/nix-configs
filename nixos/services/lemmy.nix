{ config, pkgs, ... }:

{
  imports = [ ./postgresql.nix ];
  services.lemmy = {
    enable = true;
    settings.hostname = "lemmy.unboiled.info";
    database.createLocally = true;
    settings.port = 8536;
    ui.port = 1284;  # non-default ui port
  };
  services.pict-rs.package = pkgs.pict-rs;  # TODO: remove on migration
  # https://join-lemmy.org/docs/administration/from_scratch.html?
  services.nginx = {
    virtualHosts."lemmy.unboiled.info" = {
      enableACME = true;
      forceSSL = true;
      # static proxyPass is not possible, since the backend is selected via map
      # set proxy_pass explicitly instead
      # needed for recommendedProxySettings to take an effect
      locations."/".extraConfig = ''
        proxy_pass $lemmy_backend;
        rewrite ^(.+)/+$ $1 permanent;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Server $host;
      '';
      extraConfig = ''
        location ~ ^/(api|pictrs|feeds|nodeinfo|.well-known) {
          proxy_pass "http://127.0.0.1:8536";
          limit_req zone=lemmy_ratelimit burst=60 nodelay;
          proxy_http_version 1.1;
          proxy_set_header Upgrade $http_upgrade;
          proxy_set_header Connection "upgrade";
          proxy_set_header Host $host;
          proxy_set_header X-Real-IP $remote_addr;
          proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
          proxy_set_header X-Forwarded-Proto $scheme;
          proxy_set_header X-Forwarded-Host $host;
          proxy_set_header X-Forwarded-Server $host;
        }
        client_max_body_size 20M;
        add_header Strict-Transport-Security "max-age=63072000";
        add_header Referrer-Policy "same-origin";
        add_header X-Content-Type-Options "nosniff";
        add_header X-Frame-Options "DENY";
        add_header X-XSS-Protection "1; mode=block";
      '';
    };
    appendHttpConfig = ''
      limit_req_zone $binary_remote_addr zone=lemmy_ratelimit:1m rate=10r/s;
      map $http_accept $lemmy_api_by_accept {
        ~^application/ 1;
        default 0;
      }
      map $request_method $lemmy_api_by_method {
        POST 1;
        default 0;
      }
      map "$lemmy_api_by_accept$lemmy_api_by_method" $lemmy_backend {
        10 "http://127.0.0.1:8536";
        01 "http://127.0.0.1:8536";
        11 "http://127.0.0.1:8536";
        default "http://127.0.0.1:1284";
      }
    '';  # TODO: 1r/s
  };
  systemd = {
    services.lemmy.serviceConfig.LimitNOFILE = 32768;
    timers.lemmy-hackrestart = {
      wantedBy = [ "timers.target" ];
      timerConfig.OnCalendar = "*-*-* *:0/20:00";
    };
    services.lemmy-hackrestart = {
      serviceConfig.Type = "oneshot";
      path = with pkgs; [ lsof gnugrep ];
      script = ''
        set -Eueo pipefail; shopt -s inherit_errexit
        FDS=$(lsof | grep lemmy | wc -l)
        echo open fds: "$FDS"
        if ((FDS > 4000)); then
          systemctl restart nginx
          systemctl restart lemmy
          systemctl restart lemmy-ui
          echo 'restarted'
        fi
      '';
    };
  };
  environment.persistence."/mnt/persist".directories = [
    { directory = "/var/lib/private"; mode = "0700"; }
    {
      directory = "/var/lib/private/pict-rs";
      user = "pict-rs"; group = "pict-rs";
    }
  ];
}
