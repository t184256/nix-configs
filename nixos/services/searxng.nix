_:

{
  services.searx = {
    enable = true;

    settings = {
      search.formats = [ "html" "json" ];  # json is what pi-web-access consumes
      server = {
        # direct bind on the nebula tunnel, no public interface
        bind_address = "192.168.99.21";
        port = 11534;
        base_url = "https://search.slop.unboiled.info";  # see slop-forward
        secret_key = "$SEARX_SECRET_KEY";  # resolved from environment file
        # internal, direct traffic, no bot-block, no rate limiter, no valkey
        limiter = false;
        public_instance = false;
        image_proxy = false;
      };
    };
    environmentFile = "/mnt/secrets/searxng";
  };

  networking.firewall.interfaces."unboiled".allowedTCPPorts = [ 11534 ];
}
