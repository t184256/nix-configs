{ lib, ... }:

let
  suffix = "@unboiled.info";
  aliases = {
    "monk" = [
      "abuse"
      "admin"
      "info"
      "root"
      "hostmaster"
      "postmaster"
      "webmaster"
      "alexander.sosedkin"
      "sosedkin.alexander"
      "aleksander.sosedkin"
      "sosedkin.aleksander"
      "alexandr.sosedkin"
      "sosedkin.alexandr"
      "aleksandr.sosedkin"
      "sosedkin.aleksandr"
      "monk+nv"
      "monk+spotify-cz"
      "monk+paypal-cz"
      "monk+steampartner"
      "monk.cz"
      "nix-on-droid"
    ];
    "shared" = [ "blackhole" ];
  };
  accounts' = lib.mapAttrs' (name: aliases': lib.nameValuePair "${name}${suffix}" {
    hashedPasswordFile = "/mnt/secrets/mail/${name}";
    aliases = map (a: "${a}${suffix}") aliases';
  }) aliases;
in

# TODO: consider integrated monitoring
{
  mailserver = {
    enable = true;
    stateVersion = 5;
    fqdn = "unboiled.info";
    domains = [ "unboiled.info" ];
    messageSizeLimit = 209715200;  # 200 MB
    x509.useACMEHost = "unboiled.info";
    enableManageSieve = true;
    localDnsResolver = false;  # I have a DNS server on the same host
    accounts = accounts';
  };

  # extra non-standard SMTP ports
  networking.firewall.allowedTCPPorts = [ 14465 15587 ];
  services.xinetd.enable = true;
  services.xinetd.services = [
    {
      name = "smtp-alt"; unlisted = true; port = 14465;
      server = "/usr/bin/env";  # must be something executable
      extraConfig = "redirect = localhost 465";
    }
    {
      name = "smtps-alt"; unlisted = true; port = 15587;
      server = "/usr/bin/env";  # must be something executable
      extraConfig = "redirect = localhost 587";
    }
  ];

  environment.persistence."/mnt/persist".directories = [
    { directory = "/var/dkim"; user = "rspamd"; group = "rspamd"; }
    {
      directory = "/var/lib/redis-rspamd";
      user = "redis-rspamd"; group = "redis-rspamd";
    }
    { directory = "/var/lib/rspamd"; user = "rspamd"; group = "rspamd"; }
    { directory = "/var/vmail"; user = "virtualMail"; group = "virtualMail"; }
  ];
}
