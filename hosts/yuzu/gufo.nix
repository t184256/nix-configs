{ inputs, pkgs, ... }:

# TODO: run smaller models on NPU, but mind amd/xdna-driver#1605

# Qwen3.8-Flash-Next (UD-Q4_K_XL + DFlash2 Q4_K_M), gfx1151-only:
# compared to gufo, it gains q8 KV, impressive parallelism and ROCm-FAST

# ?????M GTT / ~??G of actual usage ???

# bench-gufo --think:
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.295s      871         63.3    651
#   8192    8193    4.011s     2043         64.1    493
#  16384   16385    7.986s     2052         62.9    558
#  32768   32769   16.152s     2029         60.8    516
#  65536   65537   34.455s     1902         64.2    513
# 131072  131073   70.355s     1863         66.6    479
# 196608  196609  107.279s     1833         68.7    351
# 260096  260097  144.250s     1803         66.2    346

# bench-gufo --nothink:
# target      pp      ttft   avg pp   decode tps    gen
#    256     259    0.313s      827         56.1    538
#   8192    8195    4.167s     1967         50.3    622
#  16384   16387    8.289s     1977         52.5    729
#  32768   32771   16.993s     1928         50.9    230
#  65536   65539   34.602s     1894         59.6    245
# 131072  131075   70.275s     1865         49.5   1024
# 196608  196611  107.315s     1832         57.3    248
# 260096  260099  144.109s     1805         48.7   1024

# bench-gufo --think --concurrency 2:
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.604s      426         43.5    528
#    256     257    0.604s      426         43.6    537
#    256     257    0.604s      426         43.6    546
#    256     257    0.607s      424         43.6    593
#    256     257    0.610s      423         43.6    546
#    256     257    0.610s      422         44.7    593
#   8192    8193    9.419s      870         38.2    619
#   8192    8193    6.817s     1407         38.0    641
#   8192    8193    9.383s      873         38.2    619
#   8192    8193    6.799s     1408         38.0    616
#   8192    8193    4.216s     1944         37.7    614
#   8192    8193    6.799s     1408         38.0    580
#  16384   16385    8.258s     1984         30.0    461
#  16384   16385   13.397s     1434         34.9    480
#  16384   16385    8.258s     1984         30.0    461
#  16384   16385   13.397s     1434         34.9    474
#  16384   16385    8.258s     1984         30.0    486
#  16384   16385   13.397s     1434         34.9    488
#  32768   32769   16.381s     2000         19.6    534
#  32768   32769   26.610s     1445         32.5    534
#  32768   32769   16.381s     2000         19.6    533
#  32768   32769   26.610s     1445         32.5    529
#  32768   32769   16.381s     2000         21.5    533
#  32768   32769   26.610s     1445         32.1    529
#  65536   65537   32.780s     1999         18.7    560
#  65536   65537   53.256s     1444         33.4    508
#  65536   65537   32.780s     1999         18.7    560
#  65536   65537   53.256s     1444         33.4    508
#  65536   65537   32.794s     1998         18.7    560
#  65536   65537   53.263s     1444         33.4    566
# 131072  131073   66.278s     1978         11.6    510
# 131072  131073  104.193s     1450         36.0    500
# 131072  131073   66.278s     1978         11.6    497
# 131072  131073  104.193s     1450         36.0    504
# 131072  131073   66.289s     1977         11.6    510
# 131072  131073  104.198s     1450         36.0    518
# 196608  196609  100.911s     1948         11.1    466
# 196608  196609  156.871s     1436         34.9    476
# 196608  196609  100.911s     1948         11.6    466
# 196608  196609  156.871s     1436         35.2    476
# 196608  196609  100.961s     1947         11.6    466
# 196608  196609  156.858s     1436         35.2    476
# 260096  260097  135.600s     1918         11.7    359
# 260096  260097  209.431s     1418         36.8    361
# 260096  260097  135.600s     1918         11.9    363
# 260096  260097  209.431s     1418         36.5    387
# 260096  260097  135.600s     1918         11.9    363
# 260096  260097  209.431s     1418         36.5    387

let
  gufo = inputs.gufo.packages.x86_64-linux.default.overrideAttrs (_: prev: {
    # make unset ("auto") effort neutral, so I can leave it on auto
    postPatch = ''
      ${prev.postPatch or ""}
      substituteInPlace src/families/qwen/text/chat_template.cpp \
        --replace-fail 'reasoning.effort.value_or(ReasoningEffort::kXHigh)' \
                       'reasoning.effort.value_or(ReasoningEffort::kMedium)'
    '';
  });
  gufoServe = inputs.gufo.lib.mkGufoServe {
    system = "x86_64-linux";
    inherit gufo;
    modality = "llm";
    host = "192.168.99.54";
    port = 11111;
    model =
      "${pkgs.qwen38-flash-next-ud-q4kxl}/" +
      "Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf";
    dflashModel = pkgs.qwen38-flash-next-dflash2-q4km;
    servedModelName = "qwen3.8-flash-next";
    context = 262144;
    speculative = "dflash2";
    sessions = 2;

    extraArgs = [
      "--mmproj" "${pkgs.qwen38-flash-next-mmproj-bf16}"
      "--served-model-name" "advisor"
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
      # Removed stale MTP-tuned env knobs (GUFO_KV_WMMA, GUFO_MIXED_MTP,
      # GUFO_VERIFY_BATCH_ROWS); the pinned gufo build does not read them.
      ExecStart = [ gufoServe ];
    };
  };

  networking.firewall.allowedTCPPorts = [ 11111 ];

  # bench-gufo [--think|--nothink] [llama-benchy args...]
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "bench-gufo" ''
      exec ${pkgs.llama-benchy-nice}/bin/llama-benchy-nice \
        --base-url http://192.168.99.54:11111/v1 \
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
