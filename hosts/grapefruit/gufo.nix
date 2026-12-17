{ inputs, pkgs, ... }:

# TODO: run smaller models on NPU, but mind amd/xdna-driver#1605

# Qwen3.8-Flash-Next, gfx1151-only:
# compared to gufo, it gains q8 KV, impressive parallelism and ROCm-FAST
# MTP is picked over DFlash2 specifically because it works better in parallel

# 86576M GTT / ~98G of actual usage ???

# bench-gufo --think:
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.321s      800         55.5    582
#   8192    8193    4.622s     1773         51.6    580
#  16384   16385    9.210s     1779         53.2    518
#  32768   32769   19.042s     1721         50.4    541
#  65536   65537   39.027s     1679         55.0    532
# 131072  131073   80.233s     1634         55.1    487
# 196608  196609  123.446s     1593         52.0    556
# 260096  260097  167.052s     1557         53.7    498

# bench-gufo --nothink:
# target      pp      ttft   avg pp   decode tps    gen
#    256     259    0.325s      798         50.9    315
#   8192    8195    4.751s     1725         46.5    714
#  16384   16387    9.176s     1786         45.5   1024
#  32768   32771   18.707s     1752         48.5    979
#  65536   65539   38.432s     1705         44.9    954
# 131072  131075   79.766s     1643         45.1    977
# 196608  196611  123.079s     1597         45.5    306
# 260096  260099  167.092s     1557         45.7    561

# bench-gufo --think --concurrency 2:
#    256     257    0.660s      390         32.5    693
#    256     257    0.660s      389         32.2    636
#    256     257    0.660s      390         32.5    693
#    256     257    0.654s      393         32.2    788
#    256     257    0.648s      397         32.0    693
#    256     257    0.648s      397         32.2    788
#   8192    8193   12.265s      668         34.8    613
#   8192    8193    8.684s     1137         31.3    631
#   8192    8193    5.150s     1591         27.7    613
#   8192    8193    8.707s     1129         31.3    631
#   8192    8193    5.199s     1576         27.7    613
#   8192    8193    8.732s     1122         31.3    626
#  16384   16385   24.620s      666         35.3    505
#  16384   16385   17.689s     1094         28.2    536
#  16384   16385   13.279s     1234         22.7    521
#  16384   16385   18.577s      960         29.0    544
#  16384   16385   23.875s      686         35.3    521
#  16384   16385   18.577s      960         29.0    544
#  32768   32769   37.263s      879         22.3    525
#  32768   32769   40.545s      814         28.1    527
#  32768   32769   43.828s      748         33.9    525
#  32768   32769   40.545s      814         28.1    518
#  32768   32769   43.828s      748         33.9    510
#  32768   32769   40.545s      814         29.1    518
#  65536   65537   68.079s      963         19.1    533
#  65536   65537   79.326s      843         27.8    676
#  65536   65537   89.778s      730         34.9    533
#  65536   65537   78.929s      846         27.0    622
#  65536   65537   89.778s      730         34.9    533
#  65536   65537   78.929s      846         27.0    594
# 131072  131073  146.557s      894         13.2    595
# 131072  131073  163.798s      809         23.9    614
# 131072  131073  147.538s      888         13.2    595
# 131072  131073  164.288s      806         23.9    592
# 131072  131073  181.038s      724         34.7    595
# 131072  131073  164.288s      806         23.9    614
# 196608  196609  217.281s      905          6.4    476
# 196608  196609  252.892s      793         23.3    486
# 196608  196609  217.281s      905          8.0    496
# 196608  196609  252.892s      793         22.0    486
# 196608  196609  217.281s      905          8.0    476
# 196608  196609  252.369s      794         22.0    456
# 260096  260097  292.595s      889          4.8    338
# 260096  260097  332.421s      794         26.6    349
# 260096  260097  292.595s      889          4.9    360
# 260096  260097  332.421s      794         26.7    378
# 260096  260097  292.595s      889          5.0    360
# 260096  260097  332.421s      794         26.8    362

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
