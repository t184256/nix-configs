{ inputs, pkgs, ... }:

# TODO: run smaller models on NPU, but mind amd/xdna-driver#1605

# Qwen3.8-Flash-Next (UD-Q4_K_XL + DFlash2 Q4_K_M), gfx1151-only:
# compared to gufo, it gains q8 KV, impressive parallelism and ROCm-FAST

# ?????M GTT / ~??G of actual usage ???

# bench-gufo --think:
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.295s      873         64.4    520
#   8192    8193    3.994s     2051         59.8    507
#  16384   16385    7.988s     2051         65.1    444
#  32768   32769   16.138s     2031         61.7    501
#  65536   65537   34.516s     1899         62.3    511
# 131072  131073   70.423s     1861         65.9    462
# 196608  196609  107.353s     1831         66.9    413
# 260096  260097  144.495s     1800         64.4    415

# bench-gufo --nothink:
# target      pp      ttft   avg pp   decode tps    gen
#    256     259    0.318s      821         52.4    330
#   8192    8195    4.224s     1940         53.4    684
#  16384   16387    8.441s     1941         50.0    290
#  32768   32771   17.079s     1919         51.6    463
#  65536   65539   34.506s     1899         51.2   1024
# 131072  131075   70.410s     1862         57.9    279
# 196608  196611  107.445s     1830         51.4    379
# 260096  260099  144.432s     1801         53.6    317

# bench-gufo --think --concurrency 2:
# target      pp      ttft   avg pp   decode tps    gen
#    256     257    0.612s      422         45.7    526
#    256     257    0.612s      421         45.7    538
#    256     257    0.612s      420         45.7    550
#    256     257    0.615s      418         45.4    552
#    256     257    0.618s      416         45.1    554
#    256     257    0.618s      416         44.8    563
#   8192    8193    9.348s      877         43.4    518
#   8192    8193    6.740s     1430         38.6    544
#   8192    8193    4.132s     1983         33.8    564
#   8192    8193    6.740s     1430         38.6    567
#   8192    8193    4.132s     1983         33.8    564
#   8192    8193    6.740s     1430         38.6    549
#  16384   16385    8.267s     1982         31.7    567
#  16384   16385   13.430s     1432         39.5    580
#  16384   16385    8.267s     1982         31.7    567
#  16384   16385   13.430s     1432         38.8    558
#  16384   16385    8.267s     1982         31.7    550
#  16384   16385   13.430s     1432         38.8    548
#  32768   32769   16.375s     2001         19.3    507
#  32768   32769   26.637s     1445         31.4    476
#  32768   32769   36.895s      888         43.5    444
#  32768   32769   26.635s     1445         31.4    476
#  32768   32769   16.388s     2000         21.8    507
#  32768   32769   26.642s     1444         32.7    476
#  65536   65537   32.818s     1997         12.6    498
#  65536   65537   53.260s     1443         35.4    514
#  65536   65537   32.818s     1997         13.4    530
#  65536   65537   53.260s     1443         35.8    514
#  65536   65537   32.818s     1997         13.6    530
#  65536   65537   53.260s     1443         32.0    514
# 131072  131073   66.304s     1977         11.6    439
# 131072  131073  104.871s     1445         36.7    444
# 131072  131073   66.304s     1977         11.6    439
# 131072  131073  104.500s     1448         36.7    444
# 131072  131073   66.304s     1977         11.6    439
# 131072  131073  104.500s     1448         36.7    434
# 196608  196609  100.946s     1948         11.1    435
# 196608  196609  156.757s     1436         39.4    404
# 196608  196609  100.946s     1948         11.8    374
# 196608  196609  156.174s     1439         39.8    404
# 196608  196609  100.952s     1948         11.8    374
# 196608  196609  156.176s     1439         39.8    400
# 260096  260097  135.577s     1918         11.3    386
# 260096  260097  209.558s     1418         36.3    374
# 260096  260097  135.577s     1918         11.3    386
# 260096  260097  209.558s     1418         36.3    407
# 260096  260097  135.577s     1918         11.3    406
# 260096  260097  209.558s     1418         36.3    396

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
      "${pkgs.qwen38-flash-next-ud-q4kxl}/UD-Q4_K_XL/" +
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
