{ inputs, pkgs, ... }:

# TODO: run smaller models on NPU, but mind amd/xdna-driver#1605

# Qwen3.8-Flash-Next (UD-Q4_K_XL + shared-Q8 MTP), gfx1151-only:
# compared to gufo, it gains q8 KV, impressive parallelism and ROCm-FAST
# MTP is picked over DFlash2 specifically because it works better in parallel

# 86576M GTT / ~98G of actual usage ???

# bench-gufo --think:
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.324s      794         51.1    606
#   8192    8193    4.651s     1762         48.9    577
#  16384   16385    9.321s     1758         51.6    480
#  32768   32769   18.640s     1758         50.0    612
#  65536   65537   37.811s     1733         48.4    593
# 131072  131073   80.848s     1621         48.1    637
# 196608  196609  124.724s     1576         49.4    477
# 260096  260097  168.809s     1541         48.6    381

# bench-gufo --nothink:
# target      pp      ttft   avg pp   decode tps    gen
#    256     259    0.326s      794         46.6    328
#   8192    8195    4.632s     1769         45.8    756
#  16384   16387    9.265s     1769         45.7    769
#  32768   32771   18.924s     1732         45.9    530
#  65536   65539   38.682s     1694         45.1   1024
# 131072  131075   80.783s     1623         44.5    926
# 196608  196611  124.518s     1579         43.8   1024
# 260096  260099  168.810s     1541         42.1    919

# bench-gufo --think --concurrency 2 (last row per size only):
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.633s      406         35.5    562
#   8192    8193   10.080s      820         32.3    655
#  16384   16385   20.187s      812         32.5    526
#  32768   32769   41.765s      785         31.9    520
#  65536   65537   82.586s      794         30.9    568
# 131072  131073  167.449s      783         29.9    504
# 196608  196609  267.676s      735         28.4    620
# 260096  260097  359.990s      723         28.8    568

let
  gufo = inputs.mbufo.packages.x86_64-linux.default.overrideAttrs (_: prev: {
    # make unset ("auto") effort neutral, so I can leave it on auto
    postPatch = ''
      ${prev.postPatch or ""}
      substituteInPlace src/models/qwen/chat_template.cpp \
        --replace-fail 'reasoning.effort.value_or(ReasoningEffort::kXHigh)' \
                       'reasoning.effort.value_or(ReasoningEffort::kMedium)'
    '';
  });
  gufoServe = inputs.mbufo.lib.mkMBufoServe {
    system = "x86_64-linux";
    mbufo = gufo;
    modality = "llm";
    host = "192.168.99.52";
    port = 11111;
#   model =
#     "${pkgs.qwen38-flash-next-ud-q4kxl}/" +
#     "Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf";
    model = pkgs.qwen38-flash-next-rocmfp4-fast-v2-repacked;
    mtpModel = pkgs.qwen38-flash-next-mtp-q80-agentionai;
    servedModelName = "qwen3.8-flash-next";
    context = 262144;
    speculative = "mtp";
    sessions = 2;

    extraArgs = [
      "--mmproj" "${pkgs.qwen38-flash-next-mmproj-bf16}"
      "--kv-quant" "q8"
    ];

    # no explicit sampling options: gufo auto-selects for thinking on and off

    # persists every 2k! writes scale as N^2 with context! 300 GB per convo!
    # basically needs sparser spacing a HDD, and a size cap to become viable
    #cacheDisk = "/var/lib/gufo";
    #cacheDiskStagingBytes = 4 * 1024 * 1024 * 1024;  # cap at ~128k context
    #cacheDiskBytes = 17 * 1024 * 1024 * 1024;  # ~4 snapshots
    # TODO: wait for a saner cache implementation, offload to RAM/HDD over LAN
  };
in
{
  users.groups.gufo = { };
  users.users.gufo = {
    isSystemUser = true;
    group = "gufo";
    extraGroups = [ "video" "render" ];
  };

  systemd.services.gufo = {
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      User = "gufo";
      Group = "gufo";
      Restart = "on-failure";
      RestartSec = "30s";
      MemorySwapMax = 0;  # let's just not
      Environment = [
        "GUFO_KV_WMMA=1"  # close-to-gufo prefill speed
        # GUFO_KV_I8=2 is the default
        # TODO: test reverts below
        "GUFO_MIXED_MTP=0" "GUFO_VERIFY_BATCH_ROWS=8"
      ];
      ExecStart = [ gufoServe ];
    };
  };

  networking.firewall.allowedTCPPorts = [ 11111 ];

  # bench-gufo [--think|--nothink] [llama-benchy args...]
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "bench-gufo" ''
      exec ${pkgs.llama-benchy-nice}/bin/llama-benchy-nice \
        --base-url http://192.168.99.52:11111/v1 \
        --model qwen3.8-flash-next \
        --tokenizer qwen3.8 \
        --pp 256 8192 16384 32768 65536 131072 196608 260096 \
        --tg 1024 --runs 5 --no-cache \
        --no-exact-tg \
        "$@"
    '')
  ];

  #environment.persistence."/mnt/persist".directories = [
  #  { directory = "/var/lib/gufo"; user = "gufo"; group = "gufo"; }
  #];
}
