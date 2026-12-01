{ inputs, pkgs, ... }:

# TODO: run smaller models on NPU, but mind amd/xdna-driver#1605

# Qwen3.8-Flash-Next (UD-Q4_K_XL + shared-Q8 MTP), gfx1151-only:
# compared to gufo, it gains q8 KV, impressive parallelism and ROCm-FAST

# 83898M GTT / ~98G of actual usage

# bench-gufo --think:
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.321s      800         35.1    883
#   8192    8193    4.985s     1643         34.5    440
#  16384   16386    9.415s     1740         34.4    515
#  32768   32769   18.681s     1754         34.2    569
#  65536   65537   37.387s     1753         34.0    679
# 131072  131073   76.810s     1706         33.4    635
# 196608  196610  122.668s     1603         32.6    219
# 260096  260098  165.971s     1567         32.4    379

# bench-gufo --nothink:
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.319s      806         35.3    459
#   8192    8193    4.561s     1796         34.5    636
#  16384   16385    9.192s     1783         34.5    533
#  32768   32769   18.288s     1792         34.4    488
#  65536   65537   37.822s     1733         33.8    502
# 131072  131073   78.991s     1659         31.9    672

# bench-gufo --think --concurrency 2 (last row per size only):
# target      pp      ttft   avg pp   decode tps    gen

let
  mbufoPkg = inputs.mbufo.packages.x86_64-linux.default.overrideAttrs (_: prev: {
    # make unset ("auto") effort neutral, so I can leave it on auto
    postPatch = ''
      ${prev.postPatch or ""}
      substituteInPlace src/models/qwen/chat_template.cpp \
        --replace-fail 'reasoning.effort.value_or(ReasoningEffort::kXHigh)' \
                       'reasoning.effort.value_or(ReasoningEffort::kMedium)'
    '';
  });
  mbufoServe = inputs.mbufo.lib.mkMBufoServe {
    system = "x86_64-linux";
    mbufo = mbufoPkg;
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
        "MBUFO_KV_WMMA=1"  # close-to-gufo prefill speed
        # MBUFO_KV_I8=2 is the default
        # TODO: test reverts below
        "MBUFO_MIXED_MTP=0" "MBUFO_VERIFY_BATCH_ROWS=8"
      ];
      ExecStart = [ mbufoServe ];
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
