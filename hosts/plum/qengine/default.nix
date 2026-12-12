{ config, lib, pkgs, ... }:

# Inkling 2 Mini on 2x RTX 3090 NVLink via QEngine (bpx03/QEngine).
# The container never touches the network.
# Replaces hosts/plum/vllm (kept, commented out in configuration.nix).

# bench-qengine: TBD

let
  image = pkgs.dockerTools.pullImage {
    imageName = "ghcr.io/bpx03/qengine";
    imageDigest =
      "sha256:dbef995a12890463a4f4fe3a2545d2c65f3297e1809ab3328dafc5cfe2a2c72e";
    arch = "amd64";
    finalImageName = "ghcr.io/bpx03/qengine";
    finalImageTag = "2.2.0";
    outputHash = "sha256-m/ayfz5V3ItBfv45I8BNXrCPkEhc7EY3OWkf9mJ/WKg=";
    outputHashAlgo = "sha256";
  };
  imageName = "ghcr.io/bpx03/qengine:2.2.0";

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
        QE_MODEL = "/app/models/inkling";
        QE_DEVICES = "0,1";  # two 3090s, P2P over NVLink

        INK_SLOTS = "2";     # serial endpoint: 8 slots are dead weight
        INK_POOL = "262144";  # cap the K/V pool at 256K rows instead of
                              # "every row that fits"

        # The measured reason to set this: every admission logged
        #   [ink cache] slot N prompt 32768: archive ~625 ms
        # i.e. a synchronous pinned-host copy ahead of prefill, roughly
        # flat in prompt size -> fixed tax per request (visible as the bad
        # pp@256 and the TTFT floor). Default is "no limit": all rows.
        # A conversation evicted without its copy is simply re-prefilled
        # when it returns - irrelevant for one-shot serial requests.
        INK_ARCHIVE_SYNC_ROWS = "0";

        # Diagnostics (drop once measured).
        #
        # QE_SCHED_TRACE takes a FILE, not a bool: one JSON line per
        # scheduler event. It has to land on the bind-mounted cache dir:
        # everything else the container writes (/root/..., overlayfs) dies
        # with the container and is invisible from the host.
        # -> host path: /var/lib/qengine/cache/sched.jsonl (owned by uid 985)
        QE_SCHED_TRACE = "/root/.cache/qengine/sched.jsonl";
        # These two print to stdout, i.e. straight into journald:
        QE_POOL_LOG = "1";    # K/V pool placement decisions
        INK_CACHE_LOG = "1";  # Inkling expert-cache behaviour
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
