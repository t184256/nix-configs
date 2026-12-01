{ config, lib, pkgs, ... }:

# Inkling 2 Mini on 2x RTX 3090 NVLink via vLLM.
# The container never touches the network.
# TODO: switch to pkgs.vllm once Ampere kernels are mailined and reach nixpkgs.

# The overarching goal is having an interactive machine (>120 tg)
# so that it can supplement the more batch-oriented grapefruit.

# bench-vllm --think:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.070s     3641        240.5   2033
#   8192    8192    0.816s    10042        228.2   2037
#  16384   16384    1.682s     9742        188.7   2036
#  32768   32768    3.522s     9304        185.5   2038
#  65536   65536    7.653s     8564        190.7   2035
# 131072  131072   17.611s     7443        169.2   2036
# 196608  196608   29.895s     6577        149.1   2034
# 262144  262144   44.462s     5896        141.8   2035
# 325632  325632   60.800s     5356        133.5   2039

# bench-vllm --nothink:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.071s     3589        232.4   2030
#   8192    8192    0.818s    10011        197.2   2038
#  16384   16384    1.689s     9700        206.7   2038
#  32768   32768    3.531s     9281        197.7   2037
#  65536   65536    7.648s     8569        175.6   2040
# 131072  131072   17.636s     7432        158.1   2039
# 196608  196608   29.860s     6584        146.7   2032
# 262144  262144   44.386s     5906        142.9   2038
# 325632  325632   60.861s     5350        107.6   2039

# bench-vllm-drafter --reps 10 x /tmp/x:
# workload tok/s   (min-max) tok/stp ms/stp  accept by position
# code     235.7 219.2-287.3    2.76  11.51  0.70 0.46 0.29 0.17 0.08 0.04 0.02
# prose    176.4 170.5-190.4    1.94  10.90  0.52 0.25 0.09 0.04 0.02 0.01 0.00
# json     307.5 285.6-359.7    3.87  12.09  0.82 0.71 0.48 0.34 0.25 0.20 0.10
# chat     213.7 205.3-232.7    2.44  11.21  0.68 0.41 0.23 0.09 0.02 0.01 0.00
# code t=1 220.5 205.6-247.6    2.52  11.35  0.66 0.41 0.25 0.12 0.05 0.02 0.00

# bench-vllm --think --concurrency 2:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.150s     1701        172.5   2033
#    256     256    0.156s     1646        171.9   2032
#    256     256    0.154s     1668        172.5   2032
#    256     256    0.157s     1629        171.9   2031
#    256     256    0.161s     1591        172.5   2030
#    256     256    0.157s     1629        171.9   2030
#   8192    8192    1.765s     4640        115.2   2037
#   8192    8192    1.557s     5359        114.1   2037
#   8192    8192    1.765s     4642        115.2   2037
#   8192    8192    1.556s     5360        114.1   2037
#   8192    8192    1.348s     6077        112.9   2037
#   8192    8192    1.556s     5360        112.5   2038
#  16384   16384    3.521s     4653        105.2   2040
#  16384   16384    2.897s     5932        109.2   2038
#  16384   16384    2.272s     7211        113.2   2037
#  16384   16384    2.838s     6012        124.6   2037
#  16384   16384    2.272s     7211        136.0   2037
#  16384   16384    2.835s     6016        145.4   2037
#  32768   32768    7.073s     4633        151.8   2039
#  32768   32768    5.495s     6499        145.3   2036
#  32768   32768    3.918s     8364        138.8   2034
#  32768   32768    5.493s     6500        145.3   2036
#  32768   32768    7.068s     4636        151.8   2038
#  32768   32768    5.493s     6500        145.3   2038
#  65536   65536    8.020s     8172         97.9   2041
#  65536   65536   11.650s     6230        119.1   2039
#  65536   65536    8.026s     8165         97.9   2037
#  65536   65536   11.653s     6227        119.1   2038
#  65536   65536   15.280s     4289        140.3   2037
#  65536   65536   11.658s     6222        119.1   2037
# 131072  131072   18.014s     7276         59.4   2038
# 131072  131072   26.642s     5496         86.3   2036
# 131072  131072   18.014s     7276         62.1   2038
# 131072  131072   26.642s     5496         85.5   2038
# 131072  131072   18.014s     7276         62.7   2038
# 131072  131072   26.642s     5496         85.8   2037
# 196608  196608   29.867s     6583        153.6   2037
# 196608  196608   50.704s     4665        149.3   2037
# 196608  196608   29.871s     6582        145.0   2037
# 196608  196608   50.707s     4665        144.5   2037
# 196608  196608   29.871s     6582        144.0   2037
# 196608  196608   50.707s     4665        144.5   2037
# 262144  262144   44.444s     5898        128.4   2032
# 262144  262144   74.417s     4205        132.5   2035
# 262144  262144   44.491s     5892        132.8   2038
# 262144  262144   74.221s     4207        134.7   2037
# 262144  262144   44.491s     5892        136.6   2038
# 262144  262144   73.956s     4213        136.8   2038
# 325632  325632   60.922s     5345        122.0   2039
# 325632  325632   98.107s     3876        123.0   2039
# 325632  325632   61.056s     5333        124.1   2039
# 325632  325632   98.175s     3870        123.0   2038
# 325632  325632   61.056s     5333        124.1   2039
# 325632  325632   98.175s     3870        123.0   2039

# On updates, run vllm-self-check and update benchmark numbers above.
# Results are rather noisy, +-10% is normal even with the default --runs 5.

let
  maxModelLen = 300 * 1024;

  maxNumBatchedTokens = 4096;  # eats into pool. hard.

  # decode graphs stay keyed by request count, [1, 2] == --max-num-seqs;
  # TODO: try going 2048/4096 at the cost of more pool.
  cudagraphSizes = [ 1 2 4 8 16 32 64 128 256 512 1024 ];
  compilationConfig = builtins.toJSON {
    cudagraph_capture_sizes = cudagraphSizes;
    prefill_cudagraph_capture_token_sizes = cudagraphSizes;
    max_cudagraph_capture_size = 1024;
  };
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
      --max-model-len ${toString maxModelLen} \
      --max-num-batched-tokens ${toString maxNumBatchedTokens} \
      --compilation-config '${compilationConfig}' \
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
          --pp 256 8192 16384 32768 65536 131072 196608 262144 \
               ${toString (maxModelLen - 2048)} \
          --tg 2048 --runs 5 --no-cache \
          "$@"
      '')
      (pkgs.writeShellScriptBin "bench-vllm-drafter" ''
        exec ${pkgs.python3}/bin/python3 "${peaster}/tools/tune/bench_step.py" \
             --url http://192.168.99.53:11111 "$@"
      '')
      (pkgs.writers.writePython3Bin "vllm-self-check" {
        libraries = [ pkgs.python3Packages.requests ];
        flakeIgnore = [ "W292" ];  # no newline at end of file, it gets eaten
      } (lib.fileContents ./self-check.py))
    ];
  };
}
