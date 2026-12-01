{ config, lib, pkgs, ... }:

# Inkling 2 Mini on 2x RTX 3090 NVLink via vLLM.
# The container never touches the network.
# TODO: switch to pkgs.vllm once Ampere kernels are mailined and reach nixpkgs.

# The overarching goal is having an interactive machine (>120 tg)
# so that it can supplement the more batch-oriented grapefruit.

# bench-vllm --think:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.073s     3515        194.6   2032
#   8192    8192    0.821s     9979        187.8   2033
#  16384   16384    1.695s     9669        192.9   2037
#  32768   32768    3.548s     9235        180.2   2034
#  65536   65536    7.679s     8535        159.9   2035
# 131072  131072   17.670s     7418        151.8   2038
# 196608  196608   29.913s     6573        147.1   2031
# 262144  262144   44.480s     5893        145.1   2034
# 305152  305152   55.280s     5520        138.8   2040

# bench-vllm --nothink:
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.073s     3501        191.8   2026
#   8192    8192    0.823s     9953        177.9   2031
#  16384   16384    1.697s     9656        194.3   2033
#  32768   32768    3.555s     9217        172.4   2033
#  65536   65536    7.692s     8521        162.2   2036
# 131072  131072   17.663s     7421        177.7   2037
# 196608  196608   29.894s     6577        140.9   2035
# 262144  262144   44.447s     5898        145.1   2038
# 305152  305152   55.316s     5516        129.9   2029

# bench-vllm-drafter --reps 10 x /tmp/x:
# workload tok/s   (min-max) tok/stp ms/stp  accept by position
# code     277.3 176.0-314.1    3.45  12.86  0.78 0.58 0.42 0.31 0.25 0.19 0.14
# prose    200.9 189.1-217.7    2.61  12.94  0.65 0.39 0.22 0.15 0.09 0.07 0.05
# json     398.9 318.6-410.0    4.97  12.56  0.93 0.85 0.64 0.50 0.43 0.33 0.30
# chat     242.2 223.7-306.6    3.27  12.92  0.74 0.52 0.36 0.25 0.19 0.13 0.08
# code t=1 263.4 201.8-330.7    3.45  13.06  0.70 0.53 0.39 0.29 0.23 0.18 0.15

# bench-vllm --think --concurrency 2: (TBD)
# target      pp      ttft   avg pp   decode tps    gen
#    256     256    0.123s     2086        167.0   2025
#    256     256    0.130s     1981        180.2   2027
#    256     256    0.136s     1876        191.1   2025
#    256     256    0.130s     1981        182.8   2027
#    256     256    0.123s     2086        174.5   2028
#    256     256    0.130s     1981        170.8   2026
#   8192    8192    1.232s     6651        166.1   2036
#   8192    8192    1.461s     5749        157.1   2035
#   8192    8192    1.690s     4848        152.7   2034
#   8192    8192    1.461s     5749        150.4   2035
#   8192    8192    1.690s     4848        152.7   2034
#   8192    8192    1.461s     5749        152.8   2034
#  16384   16384    3.424s     4785        144.5   2040
#  16384   16384    2.762s     6293        143.1   2040
#  16384   16384    2.100s     7801        144.3   2040
#  16384   16384    2.762s     6293        144.4   2040
#  16384   16384    3.424s     4785        144.5   2040
#  16384   16384    2.762s     6293        144.4   2039
#  32768   32768    3.928s     8342        134.7   2032
#  32768   32768    5.520s     6475        140.6   2033
#  32768   32768    7.111s     4608        134.8   2034
#  32768   32768    5.520s     6475        134.7   2033
#  32768   32768    3.928s     8342        134.7   2032
#  32768   32768    5.520s     6475        134.7   2033
#  65536   65536   15.304s     4282        134.6   2032
#  65536   65536   11.669s     6220        117.9   2032
#  65536   65536    8.033s     8158        101.2   2031
#  65536   65536   11.669s     6220        117.8   2032
#  65536   65536   15.304s     4282        125.4   2032
#  65536   65536   11.669s     6220        113.3   2032
# 131072  131072   17.974s     7292         62.4   2036
# 131072  131072   26.652s     5501         80.6   2035
# 131072  131072   35.329s     3710         98.9   2036
# 131072  131072   26.679s     5490         80.6   2035
# 131072  131072   35.301s     3713         98.9   2036
# 131072  131072   26.665s     5492         81.2   2036
# 196608  196608   30.218s     6506         44.2   2036
# 196608  196608   44.958s     4900         72.3   2036
# 196608  196608   30.218s     6506         44.2   2036
# 196608  196608   44.952s     4900         72.3   2036
# 196608  196608   59.687s     3294        100.5   2035
# 196608  196608   44.952s     4900         72.3   2036
# 262144  262144   44.252s     5924        134.1   2034
# 262144  262144   73.203s     4245        130.3   2034
# 262144  262144   44.252s     5924        130.2   2034
# 262144  262144   73.203s     4245        128.4   2033
# 262144  262144   44.319s     5915        126.6   2034
# 262144  262144   73.237s     4241        128.4   2033
# 305152  305152   55.218s     5526        140.6   2033
# 305152  305152   89.787s     3990        143.3   2032
# 305152  305152   55.218s     5526        144.9   2033
# 305152  305152   89.536s     3995        142.8   2034
# 305152  305152   55.218s     5526        140.6   2034
# 305152  305152   89.536s     3995        140.1   2035

# On updates, run vllm-self-check and update benchmark numbers above.
# Results are rather noisy, +-10% is normal even with the default --runs 5.

let
  maxModelLen = 300 * 1024;

  maxNumBatchedTokens = 4096;  # eats into pool. hard.

  compilationConfig = builtins.toJSON {
    mode = 0;
    cudagraph_mode = "FULL_DECODE_ONLY";
  };

  # uniform k=7, no adaptive ladder
  speculativeConfig = "{\"method\":\"dflash\",\"model\":\"/drafter\",\"num_speculative_tokens\":7}";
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

  # Jrod's DFlash2 fixes: 4 anchored edits to vllm's dflash/eagle/qwen3_dflash2
  # code. Vendored, pinned by rev; same fail-fast discipline as peaster's patch.
  dflash2 = pkgs.fetchFromGitHub {
    owner = "TheInfamousJrod";
    repo = "inkling2-dflash2-vllm";
    rev = "95aed03f10c3835c56acd5578542746cb25f0f11";
    hash = "sha256-gM+gVj8uqiolE80St5ulthnMX/Q/W/IuMoFwDlc8TRs=";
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
      cp ${dflash2}/apply_dflash2_patches.py $out/patches/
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
  drafterFlat = flatten "inkling2-dflash2-flat" pkgs.inkling2-dflash2;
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
        '${speculativeConfig}' \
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
        "${drafterFlat}:/drafter:ro"
        "${sm86}:/opt/club3090/vllm-sm86:ro"
        "${launch}:/usr/local/bin/vllm-launch:ro"
        "/var/lib/vllm/triton:/root/.triton/cache"
        "/var/lib/vllm/humming:/root/.humming"
        "/var/lib/vllm/flashinfer:/root/.cache/flashinfer"
        "/var/lib/vllm/vllm:/root/.cache/vllm"
        "/var/lib/vllm/exts:/var/cache/vllm-exts" # pin-keyed _inkling_sm80_cuda
      ];
      entrypoint = "/bin/bash";
      cmd = [ "/usr/local/bin/vllm-launch" ];
      environment = {
        VLLM_USE_BREAKABLE_CUDAGRAPH = "0";  # otherwise auto-enabled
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
      # boot is ~40 s warm, several minutes cold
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
