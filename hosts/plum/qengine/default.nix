{ config, lib, pkgs, ... }:

# Qwen4-35B-A3B on 2x RTX 3090 NVLink via QEngine (bpx03/QEngine), following
# club-3090's dual slug models/qwen4-35b-a3b/qengine/compose/dual/
# qengine-int4-denseint8, with checkpoint B (INT4 dense layers).
# The container never touches the network.
#
# Previously served here: Inkling 2 Mini (same engine, single-card slug),
# before that hosts/plum/vllm - both still importable for rollback.
#
# This image must ship build/libqflash_q35.so or the Flash-Next engine will
# not know the arch; check after a pin change:
#   podman run --rm <image> ls /app/build

# bench-qengine --think, Qwen4-35B-A3B checkpoint B: three seats, KV pool
# 898048 tokens, n-gram table pinned. This is the wrapper's own default
# invocation (tg 4096, five runs per point), so it is the reference table:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.049s     5193        307.5   4096
#   8192    8192    0.562s    14567        273.2   4096
#  16384   16384    1.127s    14538        301.3   4096
#  32768   32768    2.273s    14417        280.2   4096
#  65536   65536    4.618s    14192        281.6   4096
# 131072  131072   11.234s    11667        293.3   4096
# 196608  196608   17.768s    11065        281.4   4096
# 245760  245760   23.191s    10597        296.9   4096
#
# Shorter generations measure start-up more than throughput, which is why the
# wrapper no longer uses them; these earlier passes ran at tg 2048 and are kept
# only as history - do not read a two-point difference between them and the
# table above as an effect of anything.
#
# The same sweep at two seats (pool 885760): parity everywhere except 131K,
# which was better with one seat less.
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.063s     4041        331.8   2048
#   8192    8192    0.570s    14374        338.0   2048
#  16384   16384    1.110s    14762        313.2   2048
#  32768   32768    2.259s    14502        300.4   2048
#  65536   65536    4.606s    14227        297.1   2048
# 131072  131072    9.734s    13466        302.6   2048
# 196608  196608   18.009s    10917        290.2   2048
#
# One boot ran with the n-gram table file-mapped instead of pinned, same three
# seats. It started out looking catastrophic at shallow depth and ended at
# parity, which is the whole story: the early points paid for a cold mapping
# (8192 -> 5312 tok/s), later ones did not (65536 -> 14268). Warm state costs
# under 9 GB more than that mapping keeps anyway, so it is off for good.
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.115s     2232        227.5   2048
#   8192    8192    1.542s     5312        226.4   2048
#  16384   16384    1.950s     8401        220.6   2048
#  32768   32768    3.677s     8912        227.1   2048
#  65536   65536    4.593s    14268        225.6   2048
# 131072  131072   11.365s    11533        215.2   2048
# 196608  196608   17.738s    11084        233.9   2048
#
# The window itself, one run each (tg 1024): 245760 still decodes normally,
# the hard cap of 262140 leaves no room for a reply at all.
# 245760  245760   22.602s    10873        278.6   1024
# 262140  262140   25.049s    10465        191.8      1
#
# bench-qengine --think --concurrency 2 (tg 1024): both requests keep moving,
# one near solo speed and the other absorbing the overlap; aggregate work per
# second beats a lone request at 8192 and 65536. Depth is where it hurts.
# target      pp      ttft   avg pp   decode tps    gen
#   8192    8192    0.954s    10096        230.2   1024
#   8192    8192    0.587s    13944        227.7   1024
#   8192    8192    0.951s    10089        233.6   1024
#  65536   65536    7.766s     9982        207.3   1024
#  65536   65536    4.712s    13907        140.9   1024
#  65536   65536    7.766s     9982        213.0   1024
# 131072  131072   21.239s     7113        220.2   1024
# 131072  131072   13.721s     9553        135.6   1024
# 131072  131072   21.344s     7039        211.9   1024
#
# The same sweep at the engine's own sixteen seats, first pass:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.043s     5893        328.4   2048
#   8192    8192    0.558s    14668        333.2   2048
#  16384   16384    1.120s    14630        300.3   2048
#  32768   32768    2.169s    15108        315.0   2048
#  65536   65536    5.280s    12413        300.1   2048
# 131072  131072   11.321s    11577        293.0   2048
# 196608  196608   17.925s    10968        296.9   2048
#
# ... and a second pass of it once the disk cache was mounted, which changed
# nothing for the fresh prompts a benchmark sends:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.048s     5306        322.3   2048
#   8192    8192    0.566s    14483        315.7   2048
#  16384   16384    1.118s    14659        299.5   2048
#  32768   32768    2.229s    14703        294.8   2048
#  65536   65536    5.321s    12315        328.7   2048
# 131072  131072   11.440s    11458        297.9   2048
# 196608  196608   17.954s    10950        293.2   2048
#
# Four simultaneous short requests still work: they finish in two waves rather
# than erroring, since a request waits for a seat instead of being refused.
#
# What this endpoint replaced, same two cards (avg pp tok/s at depth, from
# the tables kept in hosts/plum/vllm and from sglang/default.nix before it was
# deleted in 8df7709; both --think, tg 1024 there, 2048 here):
#   target    sglang Qwen3.8-27B   vllm Inkling 2 Mini   this
#      8192                3271                 9979     14335
#     16384                3114                 9669     14467
#     32768                2761                 9235     14706
#     65536                2262                 8535     14398
#    131072                1661                 7418     11627
#    196608                1313                 6573     11014
#    245760                   -                    -     10873
#   ttft at 131K: sglang 78.9 s, vllm 17.7 s, here 11.3 s
#   decode at depth: sglang ~90-125, vllm ~145-195, here ~290-300
# So: about 4-8x sglang's dense 27B, 1.4-1.8x over the best Inkling run this
# rig has seen, and the depth cliff moved out past 196K where Inkling fell off.
#
# On updates, run qengine-self-check and update benchmark numbers above.

let
  image = pkgs.dockerTools.pullImage {
    imageName = "ghcr.io/bpx03/qengine";
    # 2.3.0: adaptive DFlash2 draft length (+11 % code, +3 % prose single
    # stream), lookup corpus moved out of the base image, MTP acceptor reset
    # per prompt, vision recovery after encoder failure.
    imageDigest =
      "sha256:83c0401aa51ec0b7442c30bbf2c772fa37be76b69dff54b5395a375ddf45c209";
    arch = "amd64";
    finalImageName = "ghcr.io/bpx03/qengine";
    finalImageTag = "2.3.0";
    outputHash = "sha256-eJqzNYG6l4iOLEPlUTGX3WqvwGPw/S9G/UbkyF1ohkg=";
    outputHashAlgo = "sha256";
  };
  imageName = "ghcr.io/bpx03/qengine:2.3.0";

  # Per-file bind mounts rather than one directory mount. A linked model dir
  # like overlays/models.nix builds is a symlink farm pointing into the store,
  # invisible inside the container, and materialising one of these trees would
  # duplicate ~44 GB in it.
  #
  # The manifest lives here rather than in overlays/ because nixpkgs.overlays
  # is autoimport.asList ./overlays: every .nix file dropped there becomes an
  # overlay, and this is data. It also only ever concerns this one host.
  #
  # The drafter is mounted as a sibling of the checkpoint under its own name:
  # that is where the Flash-Next engine looks it up.
  modelFiles = import ./model-files.nix;
  fetchModelFile = repo: name: hash:
    pkgs.fetchurl {
      inherit name hash;
      url = "https://huggingface.co/${repo}/resolve/main/${name}";
    };
  bindsFor = repo: dest: files:
    map (n: "${fetchModelFile repo n (builtins.getAttr n files)}:${dest}/${n}")
      (builtins.attrNames files);
  modelMounts = bindsFor
    "bpx03/Qwen4-35B-A3B-INT4-DenseINT4-QEngine"
    "/app/models/Qwen4-35B-A3B-QE"
    modelFiles.qwen4;
  drafterMounts = bindsFor
    "RadixArk/Qwen4-35B-A3B-Dflash2"
    "/app/models/Qwen4-35B-A3B-DFlash2"
    modelFiles.dflash2;

  # the image only has python3, no curl: probe /health with the stdlib
  healthCmd = "python3 -c 'import urllib.request; urllib.request.urlopen(\"http://127.0.0.1:8080/health\", timeout=5)' || exit 1";

  # `--ipc=host` and `--ulimit memlock=-1` are needed for the pinned host
  # memory (the idle-conversation archive); see the README.
  extraOptions = [
    "--device=nvidia.com/gpu=all"  # CDI, see cdi-generator below
    "--ipc=host"
    "--ulimit" "memlock=-1:-1"
    "--health-cmd=${healthCmd}"
    "--health-interval=10s"
    "--health-timeout=10s"
    "--health-retries=90"
    "--health-start-period=900s"  # generous, like vllm
  ];
in
{
  config = {
    networking.firewall.allowedTCPPorts = [ 11111 ];

    environment.persistence."/mnt/persist".directories = [
      { directory = "/var/lib/qengine"; user = "qengine"; group = "qengine"; }
    ];

    virtualisation.podman.enable = true;
    hardware.nvidia-container-toolkit.enable = true;

    users.groups.qengine = { gid = 985; };
    users.users.qengine = {  # for capping resources and limiting networking
      isSystemUser = true;
      group = "qengine";
      uid = 985;
      # rootless podman needs its own subordinate range
      subUidRanges = [ { startUid = 362144; count = 65536; } ];
      subGidRanges = [ { startGid = 362144; count = 65536; } ];
      home = "/var/lib/qengine";
      createHome = true;
      linger = true;
    };
    systemd.slices."user-${toString config.users.users.qengine.uid}" = {
      sliceConfig = {
        IPAddressAllow = "127.0.0.0/8 ::1/128 192.168.99.0/24 10.202.0.0/16";
        IPAddressDeny = "any";
      };
    };

    virtualisation.oci-containers.containers.qengine = {
      image = imageName;
      ports = [ "192.168.99.53:11111:8080" ];  # same LAN endpoint as vllm
      volumes = modelMounts ++ drafterMounts ++ [
        "/var/lib/qengine/cache:/root/.cache/qengine"  # tune table + stats
        # Cold tier under the RAM archive: released conversations land here as
        # <hash>_<tokens>.qfk. Not a free-space check, so the cap below is sized
        # against this volume's 141 GB spare. Writable by anyone because a
        # rootless container writes as its mapped subordinate uid.
        "/mnt/hdd/fast/qengine:/kv-offload"
      ];
      environment = {
        # Same shape as the club-3090 dual slug for this model, which sets no
        # engine knobs at all beyond the three below and passes the rest
        # through unset (the engine sizes them itself).
        QE_MODEL = "/app/models/Qwen4-35B-A3B-QE";
        QE_DEVICES = "0,1";  # P2P over NVLink

        # Three tiers for stored context, in order of speed:
        #   VRAM  the pool holds 898048 tokens at three seats ~= 3.4 windows
        #   RAM   the archive's hot tier, pinned host RAM (below)
        #   NVMe  --disk-cache below it, on /mnt/hdd/fast
        # Three seats therefore seat about three full-length conversations at
        # once; anything past that gets archived rather than squeezing the pool,
        # which is what made deep prefills slow at sixteen seats.
        #
        # Seats are named per engine - the generic variable does nothing here,
        # as the boot log says:
        #   [settings] QE_MAX_SEQS=2 is set but has no effect for
        #              Qwen3.8-Flash-Next (seats: ... Flash-Next FLASH_MAX_SEQS)
        FLASH_MAX_SEQS = "3";

        # Host-RAM plan: pinned table 20.8 + archive 16 + prefixes 4, against
        # ~85 GB of pins at the untouched defaults.
        #
        # Disk mode for the n-gram table (FLASH_NGRAM_PIN=0) was tried and is
        # not a saving worth having: the engine keeps 12.0 GB of it resident
        # either way, so locking all 20.8 costs under 9 GB more while unpinned
        # drafting lost ~25 % of decode (225 vs 300 tok/s) and the first points
        # of a sweep halved until the pages came in.
        FLASH_NGRAM_PIN = "1";      # full table locked, not file-mapped
        FLASH_KV_ARCHIVE_GB = "16"; # hot tier above the disk cache
        FLASH_PREFIX_GB = "4";      # pinned system prompts
        QE_SNAPSHOTS = "4";         # per seat, ~150 MB each

        QE_THINKING_BUDGET = "low:8192,high:16384,xhigh:32768";
        QE_SAMPLING_THINKING = "presence_penalty=1.5";

        # Their compose wraps the entrypoint to inject these; run.sh appends
        # QE_EXTRA_ARGS to app.py instead. Vision off: no torch dependency,
        # no pinned host RAM for the encoder. --burst-wait 0 because a serial
        # endpoint never has a burst to wait for. The disk-cache cap is not a
        # free-space check: size it to what /mnt/hdd/fast can spare.
        # One line: run.sh interpolates this into the command unquoted.
        QE_EXTRA_ARGS = "--served-name qwen4-35b-a3b --think 1 --vision 0 "
          + "--burst-wait 0 --disk-cache /kv-offload/qwen4-35b-a3b "
          + "--disk-cache-gb 96";
      };
      extraOptions = extraOptions;
      podman.user = "qengine";
      podman.sdnotify = "healthy";  # ready means it answers
      autoStart = true;
    };

    systemd.services.qengine-image-load = {
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      before = [ "podman-qengine.service" ];
      requiredBy = [ "podman-qengine.service" ];
      unitConfig.RequiresMountsFor = "/mnt/persist";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "qengine";
        Environment = [
          "XDG_CONFIG_HOME=/var/lib/qengine/podman/config"
          "XDG_DATA_HOME=/var/lib/qengine/podman/data"
          "XDG_CACHE_HOME=/var/lib/qengine/podman/cache"
          "TMPDIR=/var/lib/qengine/tmp"  # must have tons of space free
          "PATH=${pkgs.podman}/bin:/run/wrappers/bin:/run/current-system/sw/bin"
        ];
      };
      # podman refuses to bind-mount a host path that does not exist,
      # so every mount target below has to be provisioned first
      preStart = ''
        install -d -o qengine -g qengine -m 700 /var/lib/qengine/tmp
        install -d -o qengine -g qengine -m 700 /var/lib/qengine/podman
        install -d -o qengine -g qengine -m 700 /var/lib/qengine/podman/config
        install -d -o qengine -g qengine -m 700 /var/lib/qengine/podman/data
        install -d -o qengine -g qengine -m 700 /var/lib/qengine/podman/cache
        install -d -o qengine -g qengine -m 755 /var/lib/qengine/cache
      '';
      script = ''
        if ! podman image exists "${imageName}"; then
          echo "importing qengine from the Nix store"
          podman load -i ${image}
        else
          echo "${imageName} already present"
        fi
      '';
    };

    systemd.services.podman-qengine = {
      after = [
        "network-online.target"
        "nvidia-container-toolkit-cdi-generator.service"
      ];
      requires = [ "nvidia-container-toolkit-cdi-generator.service" ];
      wants = [ "network-online.target" ];
      unitConfig.RequiresMountsFor = lib.mkAfter [ "/mnt/persist" "/mnt/hdd" ];
      serviceConfig.Environment = [
        "PODMAN_SYSTEMD_UNIT=%n"
        "XDG_CONFIG_HOME=/var/lib/qengine/podman/config"
        "XDG_DATA_HOME=/var/lib/qengine/podman/data"  # reuse the loaded image
        "XDG_CACHE_HOME=/var/lib/qengine/podman/cache"
        "PATH=${pkgs.podman}/bin:/run/wrappers/bin:/run/current-system/sw/bin"
      ];
      # oci-containers gives Type=notify and Restart=on-failure;
      # sdnotify=healthy means the timeout covers slow boots
      serviceConfig.TimeoutStartSec = lib.mkForce "900s";  # over oci's 0
      serviceConfig.RestartSec = "30s";
    };

    # the disk cache volume for the container above; it writes as its mapped
    # subordinate uid, which no ordinary owner would cover
    systemd.tmpfiles.rules = [ "d /mnt/hdd/fast/qengine 0777 - - -" ];

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "bench-qengine" ''
        exec ${pkgs.llama-benchy-nice}/bin/llama-benchy-nice \
          --base-url http://192.168.99.53:11111/v1 \
          --model qwen4-35b-a3b \
          --tokenizer qwen4-35b-a3b \
          # Stops below the advertised ceiling on purpose: /v1/models says
          # max_prompt_tokens=262140 in a 262144-token window, and filling it
          # exactly starves the reply (a 262140 prompt generated one token).
          --pp 256 8192 16384 32768 65536 131072 196608 245760 \
          # 4096 generated tokens per point: at ~300 tok/s that is a little
          # over ten seconds of decode, which is long enough for the token rate
          # to mean something; shorter generations measure start-up.
          --tg 4096 --runs 5 --no-cache \
          "$@"
      '')
      (pkgs.writers.writePython3Bin "qengine-self-check" {
        libraries = [ pkgs.python3Packages.requests ];
        flakeIgnore = [ "W292" ];  # no newline at end of file, it gets eaten
      } (lib.fileContents ./self-check.py))
    ];
  };
}
