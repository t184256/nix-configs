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

# bench-qengine --think (tg 2048), Qwen4-35B-A3B checkpoint B, two seats.
# Median of five runs per point; llama-benchy sends them one at a time
# (--concurrency defaults to 1), so nothing here is an overlap effect. Going
# from sixteen seats to two left the pool line untouched and moved only the two
# deepest points beyond run-to-run spread: +15 % at 64K, +16 % at 131K.
# Mechanism unproven - presumably fourteen idle state blocks stopped getting in
# the way of large context-parallel batches.
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.063s     4041        331.8   2048
#   8192    8192    0.570s    14374        338.0   2048
#  16384   16384    1.110s    14762        313.2   2048
#  32768   32768    2.259s    14502        300.4   2048
#  65536   65536    4.606s    14227        297.1   2048
# 131072  131072    9.734s    13466        302.6   2048
# 196608  196608   18.009s    10917        290.2   2048
#
# The window itself, one run each (tg 1024): 245760 still decodes normally,
# the hard cap of 262140 leaves no room for a reply at all.
# 245760  245760   22.197s    11072        297.6   1024
# 262140  262140   25.049s    10465        191.8      1
#
# The same sweep at the engine's own sixteen seats (a single run per point,
# then five again once the disk cache was mounted: it changed nothing for the
# fresh prompts a benchmark sends):
#    256  0.043s  5893 |  8192  0.558s 14668 | 16384  1.120s 14630
#  32768  2.169s 15108 | 65536  5.280s 12413 | 131072 11.321s 11577
# 196608 17.925s 10968
#   256  0.048s  5306 |  8192  0.566s 14483 | 16384  1.118s 14659
#  32768  2.229s 14703 | 65536  5.321s 12315 | 131072 11.440s 11458
# 196608 17.954s 10950
#
# Four simultaneous short requests still work: they finish in two waves rather
# than erroring, since a request waits for a seat instead of being refused.
#
# For scale, the last Inkling 2 Mini measurement on this rig (slots=2,
# pool 262144, archive bound off; server-side pp@N tok/s):
#   8K ~9560 · 16K ~8810 · 32K ~8250 · 65K ~7660 · 131K ~6690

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
        # QEngine's disk prompt cache (--disk-cache below): archived prefixes,
        # so a long system prompt stops costing prefill after the first turn.
        # Writable by anyone because a rootless container writes here as its
        # mapped subordinate uid, which no ordinary owner would cover.
        "/mnt/hdd/fast/qengine:/kv-offload"
      ];
      environment = {
        # Same shape as the club-3090 dual slug for this model, which sets no
        # engine knobs at all beyond the three below and passes the rest
        # through unset (the engine sizes them itself).
        QE_MODEL = "/app/models/Qwen4-35B-A3B-QE";
        QE_DEVICES = "0,1";  # P2P over NVLink

        # Sixteen seats claim 59 MB of recurrent state each per card at start
        # and lend nothing back ("dynamic slots: max 16, 16 claimed at start")
        # while the experts are already fully resident; a serial endpoint cannot
        # use them. Flash-Next names its own seats separately, as its boot log
        # says when asked with the generic variable:
        #   [settings] QE_MAX_SEQS=2 is set but has no effect for
        #              Qwen3.8-Flash-Next (seats: ... Flash-Next FLASH_MAX_SEQS)
        FLASH_MAX_SEQS = "2";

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
          + "--disk-cache-gb 128";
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
          --tg 2048 --runs 5 --no-cache \
          "$@"
      '')
      (pkgs.writers.writePython3Bin "qengine-self-check" {
        libraries = [ pkgs.python3Packages.requests ];
        flakeIgnore = [ "W292" ];  # no newline at end of file, it gets eaten
      } (lib.fileContents ./self-check.py))
    ];
  };
}
