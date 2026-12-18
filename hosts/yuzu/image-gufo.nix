{ inputs, pkgs, ... }:

# Qwen-Image-2.1 served by gufo, fronted by llama-swap so it autounloads.

let
  listenHost = "192.168.99.54";
  swapPort = 11444;
  gufo = inputs.gufo.packages.x86_64-linux.default;

  # ${PORT} is substituted by llama-swap
  gufoImageServe = inputs.gufo.lib.mkGufoServe {
    system = "x86_64-linux";
    inherit gufo;
    modality = "image";
    host = "127.0.0.1";
    port = "\${PORT}";
    model = pkgs.qwen-image-2_1;
    servedModelName = "qwen-image-2.1";
  };

  configFile = (pkgs.formats.yaml { }).generate "llama-swap-gufo.yaml" {
    healthCheckTimeout = 120;  # ~30 GiB of weights to upload before ready
    models = {
      "qwen-image-2.1" = {
        name = "Qwen-Image 2.1";
        cmd = gufoImageServe;
        ttl = 900;  # unload after 15m
        capabilities = {
          "in" = [ "text" "image" ];
          out = [ "image" ];
          disableAuto = true;
        };
      };
    };
  };
in
{
  systemd.services.llama-swap = {
    description = "llama-swap proxying gufo/qwen-image-2.1";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      User = "gufo";
      Group = "gufo";
      Restart = "on-failure";
      RestartSec = "10s";
      MemorySwapMax = 0;  # same rule as the text service
      ExecStart = ''
        ${pkgs.llama-swap}/bin/llama-swap \
          --config ${configFile} \
          --listen ${listenHost}:${toString swapPort}
      '';
    };
  };

  networking.firewall.allowedTCPPorts = [ swapPort ];
}
