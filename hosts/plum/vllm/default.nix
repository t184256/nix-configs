{ config, lib, pkgs, ... }:

# Inkling 2 Mini on 2x RTX 3090 NVLink via vLLM.
# The container never touches the network.
# TODO: switch to pkgs.vllm once Ampere kernels are mailined and reach nixpkgs.

# The overarching goal is having an interactive machine (>120 tg)
# so that it can supplement the more batch-oriented grapefruit.

# bench-vllm --think:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.072s     3568        214.0   2034
#   8192    8192    1.149s     7129        211.2   2039
#  16384   16384    2.339s     7005        204.4   2038
#  32768   32768    4.880s     6715        190.7   2036
#  65536   65536   10.627s     6167        185.1   2038
# 131072  131072   24.761s     5294        164.6   2032
# 196608  196608   42.473s     4629        157.0   2038
# 262144  262144   63.701s     4115        138.6   2036
# 325632  325632   87.679s     3714        139.2   2036

# bench-vllm --nothink:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.074s     3455        211.8   2025
#   8192    8192    1.149s     7132        198.2   2034
#  16384   16384    2.337s     7009        196.8   2038
#  32768   32768    4.879s     6716        195.4   2034
#  65536   65536   10.629s     6166        185.9   2037
# 131072  131072   24.760s     5294        165.4   2038
# 196608  196608   42.442s     4632        140.2   2035
# 262144  262144   63.683s     4116        158.6   2036
# 325632  325632   87.682s     3714        127.6   2029

# bench-vllm --think --concurrency 2:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.135s     1900        187.8   2034
#    256     256    0.129s     1984        180.9   2033
#    256     256    0.135s     1900        174.0   2032
#    256     256    0.129s     1984        171.4   2031
#    256     256    0.132s     1933        174.0   2030
#    256     256    0.128s     2001        174.3   2030
#   8192    8192    2.333s     3511        171.2   2035
#   8192    8192    1.805s     4965        167.1   2034
#   8192    8192    1.278s     6410        166.4   2035
#   8192    8192    1.806s     4960        165.0   2034
#   8192    8192    2.333s     3511        166.4   2035
#   8192    8192    1.806s     4960        165.0   2036
#  16384   16384    2.469s     6636        146.7   2037
#  16384   16384    3.592s     5055        152.9   2036
#  16384   16384    2.476s     6617        159.2   2037
#  16384   16384    3.596s     5046        161.2   2037
#  16384   16384    2.476s     6617        159.2   2037
#  16384   16384    3.596s     5046        161.2   2037
#  32768   32768    5.046s     6494        120.2   2037
#  32768   32768    7.432s     4916        139.3   2038
#  32768   32768    5.046s     6493        120.2   2037
#  32768   32768    7.432s     4916        136.3   2037
#  32768   32768    5.046s     6493        120.2   2037
#  32768   32768    7.432s     4916        136.3   2038
#  65536   65536   21.396s     3063        148.5   2036
#  65536   65536   16.087s     4572        117.9   2035
#  65536   65536   10.778s     6080         87.3   2036
#  65536   65536   16.087s     4572        113.4   2036
#  65536   65536   21.396s     3063        139.6   2036
#  65536   65536   16.088s     4571        113.4   2036
# 131072  131072   24.933s     5257         52.4   2032
# 131072  131072   37.436s     3941         84.1   2032
# 131072  131072   24.933s     5257         52.4   2032
# 131072  131072   37.436s     3941         84.1   2032
# 131072  131072   24.933s     5257         52.4   2032
# 131072  131072   37.434s     3941         84.1   2032
# 196608  196608   42.618s     4613         35.4   2036
# 196608  196608   64.162s     3454         60.7   2036
# 196608  196608   42.618s     4613         35.4   2036
# 196608  196608   64.162s     3454         60.7   2036
# 196608  196608   42.626s     4612         35.9   2036
# 196608  196608   64.166s     3453         61.0   2036
# 262144  262144   63.899s     4102         25.5   2037
# 262144  262144   96.397s     3068         62.7   2034
# 262144  262144   64.026s     4094         26.5   2032
# 262144  262144   96.460s     3064         63.2   2033
# 262144  262144   64.026s     4094         26.5   2034
# 262144  262144   96.460s     3064         61.0   2036
# 325632  325632   87.823s     3708        122.2   2037
# 325632  325632  139.612s     2705        123.5   2037
# 325632  325632   87.823s     3708        122.2   2037
# 325632  325632  139.612s     2705        123.5   2036
# 325632  325632   87.942s     3703        122.2   2037
# 325632  325632  139.672s     2702        123.1   2036



# On updates, run vllm-self-check and update benchmark numbers above.
# Results are rather noisy, +-10% is normal even with the default --runs 5.

let
  image = pkgs.dockerTools.pullImage {
    imageName = "vllm/vllm-openai";
    imageDigest =
      "sha256:c2dc759f5984f69c1e2418c6af7c26eb756f5ed2a8934c768ae1253645d1449e";
    arch = "amd64";
    finalImageName = "docker.io/vllm/vllm-openai";
    finalImageTag = "inkling-2-mini";
    outputHash = "sha256-pPhWBA8dMt6P7qcAnniP5sESBxrdqYR2EkvGw8terlI=";
    outputHashAlgo = "sha256";
  };

  peaster = pkgs.fetchFromGitHub {
    owner = "peaster";
    repo = "inkling-2-mini-vllm-2x3090";
    rev = "fd4fed5108531b1a4dbbde722c4f929455506153";
    hash = "sha256-isPCAYAH0clg9/H8m+aMPRvfoSGtmhTYVH7nzjz60gY=";
  };

  # general-arch kernels: the per-commit wheel of the base image's vLLM
  # commit (bf4a317ee); only the two extension .so files are taken from it
  wheel = pkgs.fetchurl {
    url = "https://wheels.vllm.ai/bf4a317ee65dba1198e420be5253334f23f2fbdc/"
      + "vllm-0.34.0rc1.dev1104%2Bgbf4a317ee-cp38-abi3-"
      + "manylinux_2_28_x86_64.whl";
    hash = "sha256-riQyYCaZecX+VYLY9Jp0p3jRwT1pmBLTxdZmrufGY6Y=";
  };

  sm86 = pkgs.stdenvNoCC.mkDerivation {
    pname = "vllm-inkling-sm86";
    version = "g7cb5dae22";
    src = peaster;
    nativeBuildInputs = [ pkgs.python3 ];
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/libs $out/patches
      install -m 0755 ${./patch.sh} $out/patch.sh
      cp ${peaster}/apply_sm86_patch.py $out/patches/
      cp ${peaster}/patches/sm86-tune.diff \
         ${peaster}/patches/draft_vocab_rank.json $out/patches/
      mkdir -p $out/csrc
      cp ${peaster}/csrc/build.sh $out/csrc/
      cp ${peaster}/csrc/inkling_sm80_cuda.cu $out/csrc/
      install -m 0644 ${./effort-budget.diff} $out/patches/effort-budget.diff
      ${pkgs.python3}/bin/python3 - ${wheel} $out/libs <<'EOF'
      import sys, zipfile
      with zipfile.ZipFile(sys.argv[1]) as z:
          for lib in ("vllm/_C_stable_libtorch.abi3.so",
                     "vllm/_moe_C_stable_libtorch.abi3.so"):
              name = lib.rsplit("/", 1)[1]
              with z.open(lib) as s, open(sys.argv[2] + "/" + name, "wb") as d:
                  d.write(s.read())
      EOF
    '';
  };

  # key for invalidating container nvcc builds: _inkling_sm80_cuda, tp2_nvlink
  extKey = builtins.substring 0 16
    (builtins.hashString "sha256" "${image} ${sm86}");
  extDir = "/var/cache/vllm-exts/${extKey}";

  model = pkgs.inkling2-mini;
  flatten = name: src: pkgs.runCommand "${name}-flat" { } ''
    mkdir -p $out
    for f in ${src}/*; do
      cp --reflink=auto "$f" $out/"$(basename "$f")"
    done
  '';
  modelFlat = flatten "inkling2-mini-flat" model;
  imageName = "docker.io/vllm/vllm-openai:inkling-2-mini";

  launch = pkgs.writeShellScript "vllm-launch" ''
    set -Eeuo pipefail; shopt -s inherit_errexit
    site="$(python3 - <<'EOF'
    import sysconfig
    print(sysconfig.get_paths()["purelib"])
    EOF
    )"
    bash /opt/club3090/vllm-sm86/patch.sh "$site" /opt/club3090/vllm-sm86
    # `none` is not an Inkling template level; map it onto `minimal`.
    # Host-RAM tier is 23.27 GB ~= 512k tokens of evictable KV.
    exec vllm serve /model \
      --served-model-name inkling-2-mini \
      --tensor-parallel-size 2 \
      --max-model-len 327680 \
      --max-num-batched-tokens 1024 \
      --no-async-scheduling \
      --max-num-seqs 2 \
      --kv-cache-memory-bytes 11178169058 \
      --kv-transfer-config \
        '{"kv_connector":"OffloadingConnector",
          "kv_role":"kv_both",
          "kv_connector_extra_config":{"cpu_bytes_to_use":23270000000}}' \
      --reasoning-parser inkling \
      --reasoning-effort-map '{"none": "minimal"}' \
      --enable-auto-tool-choice \
      --tool-call-parser inkling \
      --speculative-config \
        '{"method":"dspark",
          "num_speculative_tokens":7,
          "draft_sample_method":"probabilistic",
          "num_speculative_tokens_per_batch_size":[[1,1,7],[2,16,3]]}' \
      --enable-prompt-tokens-details \
      --enable-per-request-metrics \
      --per-request-spec-decode-metrics summary \
      --disable-access-log-for-endpoints \
        /health,/metrics,/v1/loads,/props,/v1/props \
      --host 0.0.0.0 --port 8000
  '';
in
{
  config = {
    networking.firewall.allowedTCPPorts = [ 11111 ];

    # the image is huge and should persist,
    # so should the triton/humming/flashinfer/vllm JIT caches
    environment.persistence."/mnt/persist".directories = [
      { directory = "/var/lib/vllm"; user = "vllm"; group = "vllm"; }
    ];

    virtualisation.podman.enable = true;
    hardware.nvidia-container-toolkit.enable = true;

    users.groups.vllm = { gid = 971; };
    users.users.vllm = {  # for capping resources and limiting networking
      isSystemUser = true;
      group = "vllm";
      uid = 971;
      # rootless podman needs its own subordinate range
      subUidRanges = [ { startUid = 296608; count = 65536; } ];
      subGidRanges = [ { startGid = 296608; count = 65536; } ];
      home = "/var/lib/vllm";
      createHome = true;
      linger = true;
    };
    systemd.slices."user-${toString config.users.users.vllm.uid}" = {
      sliceConfig = {
        IPAddressAllow = "127.0.0.0/8 ::1/128 192.168.99.0/24 10.202.0.0/16";
        IPAddressDeny = "any";
      };
    };

    virtualisation.oci-containers.containers.vllm = {
      image = imageName;
      ports = [ "192.168.99.53:11111:8000" ];
      volumes = [
        "${modelFlat}:/model:ro"
        "${sm86}:/opt/club3090/vllm-sm86:ro"
        "${launch}:/usr/local/bin/vllm-launch:ro"
        # boot is ~40 s warm, several minutes cold
        "/var/lib/vllm/triton:/root/.triton/cache"
        "/var/lib/vllm/humming:/root/.humming"
        "/var/lib/vllm/flashinfer:/root/.cache/flashinfer"
        "/var/lib/vllm/vllm:/root/.cache/vllm"
        "/var/lib/vllm/exts:/var/cache/vllm-exts" # pin-keyed _inkling_sm80_cuda
      ];
      entrypoint = "/bin/bash";
      cmd = [ "/usr/local/bin/vllm-launch" ];
      environment = {
        HF_HUB_OFFLINE = "1";  # weights come from the store, never from HF
        TRANSFORMERS_OFFLINE = "1";
        VLLM_NO_USAGE_STATS = "1";
        DO_NOT_TRACK = "1";
        NCCL_DEBUG = "WARN";
        CUDA_DISABLE_PERF_BOOST = "1";
        OMP_NUM_THREADS = "1";
        NCCL_CUMEM_ENABLE = "0";
        NCCL_P2P_LEVEL = "NVL"; # pin NCCL P2P to NVLink, not PCIe
        # Everything but convtail: the tail-only conv-state manager has
        # no resumable state once a conversation is demoted, so the CPU
        # kv tier stops serving it; stock sliding-window layout instead.
        INKLING_SM86_TUNE = "adaptive,dvocab,humming,router,tiles,nvlgather";
        # no expandable_segments:
        #  custom all-reduce shares buffers over CUDA IPC,
        #  which that allocator cannot export
        PYTORCH_CUDA_ALLOC_CONF = "max_split_size_mb:512";
        # keyed build tree for the two in-container nvcc steps:
        SM86_EXT_DIR = extDir;  # _inkling_sm80_cuda
        TORCH_EXTENSIONS_DIR = "${extDir}/torch_extensions";  # tp2_nvlink.
      };
      extraOptions = [
        "--device=nvidia.com/gpu=all"  # CDI, see cdi-generator below
        "--shm-size=32g"  # must fit cpu_bytes_to_use + room for NCCL buffers
        "--ulimit" "memlock=-1:-1"
        "--health-cmd=curl -sf http://127.0.0.1:8000/health || exit 1"
        "--health-interval=10s"
        "--health-timeout=10s"
        "--health-retries=90"
        "--health-start-period=900s"  # cold JIT caches, generous
      ];
      podman.user = "vllm";
      podman.sdnotify = "healthy";  # ready means it answers
      autoStart = true;
    };

    systemd.services.vllm-image-load = {
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      before = [ "podman-vllm.service" ];
      requiredBy = [ "podman-vllm.service" ];
      unitConfig.RequiresMountsFor = "/mnt/persist";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "vllm";
        Environment = [
          "XDG_CONFIG_HOME=/var/lib/vllm/podman/config"
          "XDG_DATA_HOME=/var/lib/vllm/podman/data"
          "XDG_CACHE_HOME=/var/lib/vllm/podman/cache"
          "TMPDIR=/var/lib/vllm/tmp"  # must have tons of space free
          "PATH=${pkgs.podman}/bin:/run/wrappers/bin:/run/current-system/sw/bin"
        ];
      };
      # podman refuses to bind-mount a host path that does not exist,
      # so every mount target below has to be provisioned first
      preStart = ''
        install -d -o vllm -g vllm -m 700 /var/lib/vllm/tmp
        install -d -o vllm -g vllm -m 700 /var/lib/vllm/podman
        install -d -o vllm -g vllm -m 700 /var/lib/vllm/podman/config
        install -d -o vllm -g vllm -m 700 /var/lib/vllm/podman/data
        install -d -o vllm -g vllm -m 700 /var/lib/vllm/podman/cache
        install -d -o vllm -g vllm -m 755 /var/lib/vllm/triton
        install -d -o vllm -g vllm -m 755 /var/lib/vllm/humming
        install -d -o vllm -g vllm -m 755 /var/lib/vllm/flashinfer
        install -d -o vllm -g vllm -m 755 /var/lib/vllm/vllm
        install -d -o vllm -g vllm -m 755 /var/lib/vllm/exts
      '';
      script = ''
        if ! podman image exists "${imageName}"; then
          echo "importing inkling-2-mini from the Nix store"
          podman load -i ${image}
        else
          echo "${imageName} already present"
        fi
      '';
    };

    systemd.services.podman-vllm = {
      after = [
        "network-online.target"
        "nvidia-container-toolkit-cdi-generator.service"
      ];
      requires = [ "nvidia-container-toolkit-cdi-generator.service" ];
      wants = [ "network-online.target" ];
      unitConfig.RequiresMountsFor = lib.mkAfter [ "/mnt/persist" ];
      serviceConfig.Environment = [
        "PODMAN_SYSTEMD_UNIT=%n"
        "XDG_CONFIG_HOME=/var/lib/vllm/podman/config"
        "XDG_DATA_HOME=/var/lib/vllm/podman/data"  # reuse the loaded image
        "XDG_CACHE_HOME=/var/lib/vllm/podman/cache"
        "PATH=${pkgs.podman}/bin:/run/wrappers/bin:/run/current-system/sw/bin"
      ];
      # oci-containers gives Type=notify and Restart=on-failure;
      # sdnotify=healthy means the timeout covers kernel compilation,
      # which takes minutes on a cold JIT cache
      serviceConfig.TimeoutStartSec = lib.mkForce "900s";  # over oci's 0
      serviceConfig.RestartSec = "30s";
    };

    environment.systemPackages = [
      (pkgs.writeShellScriptBin "bench-vllm" ''
        exec ${pkgs.llama-benchy-nice}/bin/llama-benchy-nice \
          --base-url http://192.168.99.53:11111/v1 \
          --model inkling-2-mini \
          --tokenizer inkling-2-mini \
          --pp 256 8192 16384 32768 65536 131072 196608 262144 325632 \
          --tg 2048 --runs 5 --no-cache \
          "$@"
      '')
      (pkgs.writers.writePython3Bin "vllm-self-check" {
        libraries = [ pkgs.python3Packages.requests ];
        flakeIgnore = [ "W292" ];  # no newline at end of file, it gets eaten
      } (lib.fileContents ./self-check.py))
    ];
  };
}
