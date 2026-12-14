{ config, lib, pkgs, ... }:

# Inkling 2 Mini on 2x RTX 3090 NVLink via QEngine (bpx03/QEngine).
# The container never touches the network.
# Replaces hosts/plum/vllm (kept, commented out in configuration.nix).

# bench-qengine: TBD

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

  model = pkgs.inkling2-mini-qengine;
  flatten = name: src: pkgs.runCommand "${name}-flat" { } ''
    mkdir -p $out
    for f in ${src}/*; do
      cp --reflink=auto "$f" $out/"$(basename "$f")"
    done
  '';
  modelFlat = flatten "inkling2-mini-qengine-flat" model;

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
      volumes = [
        "${modelFlat}:/app/models/inkling:ro"
        "/var/lib/qengine/cache:/root/.cache/qengine"  # tune table + stats
      ];
      environment = {
        # Baseline shape follows the club-3090 QEngine slug for this model
        # (models/inkling-2-mini/qengine/compose/single/nvfp4-mxfp8/dspark.yml):
        # QE_MODEL plus the device list, every other knob left at its default.
        QE_MODEL = "/app/models/inkling";
        QE_DEVICES = "0,1";  # P2P over NVLink (their slug is single-card)

        # The two measured departures: a serial endpoint needs two
        # conversations rather than the default eight, and a fixed pool
        # rather than "every row that fits". Together they took server-side
        # pp@8K from ~7500 to ~9100.
        INK_SLOTS = "2";
        INK_POOL = "262144";

        # No synchronous pinned-host copy ahead of admission: every request
        # used to log "[ink cache] slot N prompt 32768: archive ~625 ms", a
        # fixed tax regardless of prompt size. A conversation evicted
        # without its copy is re-prefilled if it ever comes back.
        INK_ARCHIVE_SYNC_ROWS = "0";

        # [ink-ctx-arch] skip the asynchronous per-reply archiving too, so a
        # finished conversation is not copied to host RAM while the next one
        # prefills. Not yet measured.
        INK_BG_REARM = "0";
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
      unitConfig.RequiresMountsFor = lib.mkAfter [ "/mnt/persist" ];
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

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "bench-qengine" ''
        exec ${pkgs.llama-benchy-nice}/bin/llama-benchy-nice \
          --base-url http://192.168.99.53:11111/v1 \
          --model inkling-2-mini \
          --tokenizer inkling-2-mini \
          --pp 256 8192 16384 32768 65536 131072 196608 262144 \
               ${toString (300 * 1024 - 2048)} \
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
