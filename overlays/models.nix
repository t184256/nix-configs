final: prev:

let
  # usage: nix run .#nixpkgs.nix-hf-hash -- ggerganov/whisper.cpp ggml-tiny.bin
  nix-hf-hash = prev.writers.writePython3Bin "nix-hf-hash" { } ''
    import base64
    import binascii
    import hashlib
    import http.client
    import sys
    import urllib.request
    repo, filename = sys.argv[1], sys.argv[2]
    url = f"https://huggingface.co/{repo}/resolve/main/{filename}"
    conn = http.client.HTTPSConnection("huggingface.co")
    conn.request("HEAD", f"/{repo}/resolve/main/{filename}")
    etag = (conn.getresponse().getheader("x-linked-etag") or "").strip('"')
    if len(etag) == 64:  # LFS: ETag is SHA-256
        h = base64.b64encode(binascii.unhexlify(etag)).decode()
    else:  # non-LFS: ETag is SHA-1; download and hash
        with urllib.request.urlopen(url) as resp:
            h = base64.b64encode(hashlib.sha256(resp.read()).digest()).decode()
    print(f"sha256-{h}")
  '';

  # path defaults to name; set explicitly when the file lives in a subdir
  fetchHF = { repo, name, hash, path ? name, rev ? "main" }: prev.fetchurl {
    inherit name hash;
    url = "https://huggingface.co/${repo}/resolve/${rev}/${path}";
  };

  # Full HuggingFace model directory (safetensors + config + tokenizer).
  # Each file entry: { path = "repo-relative/path"; hash = "sha256-..."; }
  # Use nix-hf-hash for large LFS files; compute sha256 of downloaded
  # content for small text files (they have SHA1 etags, not SHA256).
  fetchHFModel = { pname, repo, files }:
    let
      fetchedFiles = builtins.listToAttrs (map # repo path -> derivation
        ({ path, hash, name ? builtins.baseNameOf path }:
          { name = path; value = fetchHF { inherit repo hash name path; }; })
        files);
      links = prev.lib.concatMapStringsSep "\n"
        (path: ''
          mkdir -p $out/${prev.lib.dirOf path}
          ln -s ${fetchedFiles.${path}} $out/${path}
        '') (builtins.attrNames fetchedFiles);
    in prev.runCommand pname { } ''
      mkdir -p $out
      ${links}
    '';

  # Shard manifest for fetchHFModel, for mixing shards with other files.
  # {nn} in templates is replaced by the 1-based shard index, 2-digit padded
  hfShardFiles =
    { nameTemplate, pathTemplate ? nameTemplate, shards }:
    let
      pad2 = i: prev.lib.fixedWidthString 2 "0" (builtins.toString i);
      sub = template: i:
        prev.lib.replaceStrings [ "{nn}" ] [ (pad2 i) ] template;
    in prev.lib.imap1
      (i: hash: { path = sub pathTemplate i; inherit hash; })
      shards;

  fetchHFSharded =
    { pname, repo, nameTemplate, pathTemplate ? nameTemplate, shards }:
    fetchHFModel {
      inherit pname repo;
      files = hfShardFiles {
        inherit nameTemplate pathTemplate shards;
      };
    };

in

rec {
  inherit nix-hf-hash;

  # plum
  # Inkling 2 Mini (Thinking Machines, 2026-11-20): 26.4B looped MoE, 3.4B
  # active, native NVFP4/MXFP8 expert weights, 1M context, vision input.
  # The DSpark drafter is mtp.safetensors. Served by vLLM (hosts/plum/vllm).
  inkling2-mini = fetchHFModel {
    pname = "inkling2-mini";
    repo = "thinkingmachines/Inkling-2-Mini";
    files = [
      {
        path = "chat_template.jinja";
        hash = "sha256-U6kDXzJVlFcEtYV2V8+wDBFlCQwGQcT3gqDL8mjMFtw=";
      }
      {
        path = "config.json";
        hash = "sha256-p6NJYB8JhMSr+ZnEgO93XYVn0h9fhLToo+A1tE8ojcI=";
      }
      {
        path = "generation_config.json";
        hash = "sha256-oIc3wHplqP32n3zwhldiEOWq1LJBQ3CQsm17DE95Bfc=";
      }
      {
        path = "hf_quant_config.json";
        hash = "sha256-fGViB9PON4ece+IJoDaw3eQ78B94FZv/BogLho7VcUM=";
      }
      {
        path = "model-00001-of-00001.safetensors";
        hash = "sha256-ZeYPUaoShNT7AiWEkIwxUnAzTZkYKLt3SvYFhFI1OdE=";
      }
      {
        path = "model.safetensors.index.json";
        hash = "sha256-wWMQZbewB4eZNSLd3Gamizq+6GkZKXf7Pct5bmO8WDg=";
      }
      {
        path = "mtp.safetensors";
        hash = "sha256-fDtlExfwH3O89OHc66Zu+LfhoerGvBceiC5pCksQodI=";
      }
      {
        path = "processor_config.json";
        hash = "sha256-1zUK3OGMi+S2B/JhyPD36rv3ILt6r2SKQ9T4Nyu6zC0=";
      }
      {
        path = "special_tokens_map.json";
        hash = "sha256-wW9Es1lFY9gnQ92wQXor4b/j4gAN+tLaS48yVUWT4aA=";
      }
      {
        path = "tiktoken/tokenizer.model";
        hash = "sha256-8XA3LdZVcokJIoIg13z2uBBKWfOKkSYqfSxAJ5BuwNg=";
      }
      {
        path = "tokenizer.json";
        hash = "sha256-fzMnJ/mj8JPdRSo5zJeOZ1difl2tGwZzqk51F08jbdY=";
      }
      {
        path = "tokenizer_config.json";
        hash = "sha256-vwk0LShROf03zhDHCHivHVLLOQ6ZAeECSGVCk6gO5jY=";
      }
    ];
  };
  # incoai/Inkling-2-Mini-DFlash2: sliding_window=2048, block_size=8 -> k=7, 1GB
  inkling2-dflash2 = fetchHFModel {
    pname = "inkling2-dflash2";
    repo = "incoai/Inkling-2-Mini-DFlash2";
    files = [
      {
        path = "config.json";
        hash = "sha256-0JTkNeuTngH8pil/Y3xa8149pLVS+OGrChgc0nihzvo=";
      }
      {
        path = "model.safetensors";
        hash = "sha256-IXmAqwDRFmk/pZRt97v9lnyvX6wfUpr9VB+9Rw3bVO4=";
      }
    ];
  };
  inkling2-mini-tokenizer = fetchHF {
    repo = "thinkingmachines/Inkling-2-Mini";
    name = "tokenizer.json";
    hash = "sha256-fzMnJ/mj8JPdRSo5zJeOZ1difl2tGwZzqk51F08jbdY=";
  };

  qwen38-27b-q4kxl = fetchHF {
    repo = "unsloth/Qwen3.8-27B-GGUF";
    name = "Qwen3.8-27B-UD-Q4_K_XL.gguf";
    hash = "sha256-Kl81ZfOc+IUQPaWRGCwSZtpkdFc3tCtFL9PmdTafEhE=";
  };
  qwen35-9b-mtp-ud-q4kxl = fetchHF {  # eGPU (gfx1102)
    repo = "unsloth/Qwen3.5-9B-MTP-GGUF";
    name = "Qwen3.5-9B-UD-Q4_K_XL.gguf";
    hash = "sha256-Ni+FotfbwCWekm1awzyg0PF/03U0ltZb/SEGOEySnT8=";
  };
  qwen35-tokenizer = fetchHF {
    repo = "Qwen/Qwen3.5-9B";
    name = "tokenizer.json";
    hash = "sha256-X55NSQGpK5l+RjwfRgVQiLbMpcphplItG59kxLuBy0I=";
  };
  qwen38-27b-mmproj-f16 = fetchHF {
    repo = "unsloth/Qwen3.8-27B-GGUF";
    name = "mmproj-F16.gguf";
    hash = "sha256-y7hBqe4GNrLsFy9buN8uqN/rAekP58YSZYHWYqC05D4=";
  };

  # Qwen Sharp chat template (v22.4.0) — terseness + thinking retention,
  # pass to llama-server via --chat-template-file
  qwen-sharp-chat-template = fetchHF {
    repo = "peculiar-ragdoll/Qwen-Sharp-Chat-Templates";
    name = "chat_template.jinja";
    hash = "sha256-zf85+ya2DckPqikucmZVxrIfYttJeEbgLkxLurlCqEo=";
  };

  qwen38-27b-q80 = fetchHF {
    repo = "unsloth/Qwen3.8-27B-GGUF";
    name = "Qwen3.8-27B-Q8_0.gguf";
    hash = "sha256-poD0SgaSDl1ol3SCN4IAaqOsyNuVdQMjNzskE5tn40g=";
  };

  qwen38-27b-autoround-int4 = fetchHFModel {
    pname = "qwen38-27b-autoround-int4";
    repo = "Frozenlock/Qwen3.8-27B-int4-AutoRound";
    files = [
      {
        path = "config.json";
        hash = "sha256-FRc9ekh8iBEqAoBHAassyPjdRjGj72fI2bssZtMN684=";
      }
      {
        path = "generation_config.json";
        hash = "sha256-uOt00V4KVmI9AMzRSVCku4f6u/hLXMAw3MkEuJn7HrU=";
      }
    ] ++ hfShardFiles {
      nameTemplate = "model-000{nn}-of-00007.safetensors";
      shards = [
        "sha256-g8CtsPEUEUKiXF95N6CScv7yuu59awev5goHb+/+O2Y="
        "sha256-bIbDkXzSKNVpnLFDXZIW4rrygVgrpCgqmGOBY2Bb5+w="
        "sha256-v7lhOz9ro9DFs++nT5LMFOxckmazQaeb9rRSR6WFd3A="
        "sha256-jp+9R2qjBVw8CohimPm+uTxSdcdIxTODV0b2ZI9trlU="
        "sha256-8M1jliHrJkENlrjAczRK4Aj2RlcqnEcTMm/0PUBs8nY="
        "sha256-VaFO550+WmWocx2JQm9N9Hfovcfap5dtQSVNivuUMvA="
        "sha256-aGbPitzMxMxqAOdLwCXxp3T7UhA7cPJnTQKIJylRpzM="
      ];
    } ++ [
      {
        path = "model_extra_tensors.safetensors";
        hash = "sha256-lBArZ8a4TmXbubrjfAC9iKwaQ/9XfOZf2IQtIxx+id4=";
      }
      {
        path = "model.safetensors.index.json";
        hash = "sha256-rfOH3uGD0QnpXNxNSYj82WbeMmhh/01mh2aSFw8eA60=";
      }
      {
        path = "preprocessor_config.json";
        hash = "sha256-OhWd/smXihhqcroIXgrWoFDzlo2LNkIY170T9ciTgfI=";
      }
      {
        path = "processor_config.json";
        hash = "sha256-2J70nOnNN/v1EBWOE8HvBj2ShkEcHskEmTLb4EhxQ7E=";
      }
      {
        path = "quantization_config.json";
        hash = "sha256-fKfHKQ1Q5hVRIAZ+L+ejHvKRMVixsHRB+VtFG87G25Q=";
      }
      {
        path = "tokenizer.json";
        hash = "sha256-BrlQk1LSr1A4GrIkfgg7gNMtXAq6kcJyyp/3Kbag5SM=";
      }
      {
        path = "tokenizer_config.json";
        hash = "sha256-eS+j8MuIsRHlTvMTTIc1MQCMTfRx0QjaF5A0JuMIqns=";
      }
      # chat_template.jinja is NOT fetched, the service passes its own
    ];
  };

  qwen38-27b-dflash2-zlab = fetchHFModel {
    pname = "qwen38-27b-dflash2-zlab";
    repo = "z-lab/Qwen3.8-27B-DFlash2";
    files = [
      {
        path = "config.json";
        hash = "sha256-hz41VlCbDaBuKWVLoA1JRIiNS16KM6/eJffrJ9Mh6YA=";
      }
      {
        path = "model.safetensors";
        hash = "sha256-Z/x21o3FqUFVEaTzlO90TWdRDNIOk7N8wsx9KOS6tlw=";
      }
    ];
  };  # requantized in hosts/plum/sglang/int8-drafter.nix

  # grapefruit
  qwen38-flash-next-ud-iq4xs = fetchHFSharded rec {
    pname = "qwen38-flash-next-ud-iq4xs";
    repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
    nameTemplate = "Qwen3.8-Flash-Next-UD-IQ4_XS-000{nn}-of-00004.gguf";
    pathTemplate = "UD-IQ4_XS/${nameTemplate}";
    shards = [
      "sha256-k/8joI5c11AfJPoW9bQV1YB9AXXgTt0+1qekG2AaTu8="
      "sha256-E9Xci5PQOeTPreWpr3A38QyX9+xOU/db0umuNKrlSus="
      "sha256-9rm1k0kIogQ3Miad10AVXQ+SHQdjodzdNFIkYxFlH4c="
      "sha256-Xei12/iUCazDlGjeyv1KSpWxPCnYihSwNWEHiXgp7DY="
    ];
  };
  qwen38-flash-next-ud-q4kxl = fetchHFSharded rec {  # for gufo
    pname = "qwen38-flash-next-ud-q4kxl";
    repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
    nameTemplate = "Qwen3.8-Flash-Next-UD-Q4_K_XL-000{nn}-of-00004.gguf";
    pathTemplate = "UD-Q4_K_XL/${nameTemplate}";
    shards = [
      "sha256-rMRAQPdNDlX7icOWcFbM5dvaG8xS6QnDum/HK16cCFg="
      "sha256-RXkq6GkHLYIpOExRx8c92VnhkVBSUrQd1xhS2XRvXOQ="
      "sha256-jHbnnURLFqZj2cjbVOWF7TsdoT7r0mGcN7DDVdqAPII="
      "sha256-Xei12/iUCazDlGjeyv1KSpWxPCnYihSwNWEHiXgp7DY="
    ];
  };
  qwen38-flash-next-mtp-q80 = fetchHF {  # for gufo, MTP sidecar
    repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
    name = "mtp-Qwen3.8-Flash-Next-Q8_0.gguf";
    path = "MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf";
    hash = "sha256-X/VAl0BqkFzzpyTHCRJM6w4+ECNe6GIpiWnpHJb6luY=";
  };

  # incoai/Qwen3.8-Flash-Next-DFlash2-GGUF, recommended over the MTP sidecar
  qwen38-flash-next-dflash2-q4km = fetchHF {  # for gufo, DFlash2 drafter
    repo = "incoai/Qwen3.8-Flash-Next-DFlash2-GGUF";
    name = "Qwen3.8-Flash-Next-DFlash2-Q4_K_M.gguf";
    hash = "sha256-LxdOWTmYx33w63yhOWGRWibyX3lE14Shg44YVuhX/w0=";
  };

  # The sidecar MBufo's own release notes use for its v2q8k runs; unlike
  # the ROCmFP4-FAST MTP artifact it has nextn.hc_head_{norm,down,up}, so
  # no repack applies (all tensors are already Q8_0/F32).
  qwen38-flash-next-mtp-q80-agentionai = fetchHF {
    repo = "agentionai/Qwen3.8-Flash-Next-MTP-Q8_0-GGUF";
    name = "Qwen3.8-Flash-Next-MTP-Q8_0.gguf";
    hash = "sha256-VU89EjDMGo4tY+MyLxEyGPPgUhVtmDKOnyH7l9tIr38=";
  };

  # ROCmFP4-FAST v2 imatrix for mbufo, ~87 GB single file, save ~10G
  qwen38-flash-next-rocmfp4-fast-v2-needs-repack = fetchHF {
    repo = "agentionai/Qwen3.8-Flash-Next-ROCmFP4-FAST-imatrix-GGUF";
    name = "Qwen3.8-Flash-Next-ROCmFP4-FAST-imatrix-v2.gguf";
    path = "v2/Qwen3.8-Flash-Next-ROCmFP4-FAST-imatrix-v2.gguf";
    hash = "sha256-HkFgyvmZrke5J21mrqV6qFF0aZ5Nlgewk/AySgq3lnQ=";
  };
  # needs repack, see below
  mbufo-rocmfp4-v2-repack = prev.stdenv.mkDerivation {
    pname = "mbufo-rocmfp4-v2-repack";
    version = "6ace8271";
    src = prev.fetchFromGitHub {
      owner = "dardeaw";
      repo = "MBufo";
      rev = "6ace82710a517cb920e1a0b582528d4924b788e1";
      hash = "sha256-787dheNjjDW4BIqoNC3EDqarn2DmEhwb49r/RhBLOcM=";
    };
    nativeBuildInputs = [ prev.gcc ];
    dontConfigure = true;
    dontInstall = true;
    buildPhase = ''
      runHook preBuild
      mkdir -p $out/bin
      $CXX -std=c++20 -O2 -I. -o $out/bin/rocmfp4-v2-repack \
        tools/qwen-flash/rocmfp4_v2_repack.cpp src/core/quant/ggml_dequant.cpp
      runHook postBuild
    '';
  };
  qwen38-flash-next-rocmfp4-fast-v2-repacked = prev.runCommand
    "qwen38-flash-next-rocmfp4-fast-v2-repacked" {} ''
      ${mbufo-rocmfp4-v2-repack}/bin/rocmfp4-v2-repack \
        ${qwen38-flash-next-rocmfp4-fast-v2-needs-repack} $out
    '';

  # gufo's vision loader requires BF16 tensors (mmproj-F16 is rejected);

  qwen38-flash-next-mmproj-bf16 = fetchHF {
    repo = "unsloth/Qwen3.8-Flash-Next-GGUF";
    name = "mmproj-BF16.gguf";
    hash = "sha256-LniPjFEdgJPHtDy4ey/X4UIoNAMYBX+PsgyG3y7+I1U=";
  };

  # Qwen-Image 2.1
  qwen-image-2_1 = fetchHFModel {
    pname = "qwen-image-2.1";
    repo = "Qwen/Qwen-Image-2.1";
    files = [
      {
        path = "model_index.json";
        hash = "sha256-zx7NEE6gkIVdYNjOwIlcHp1u5Bsvh+Ixtni+7NHPeAk=";
      }
      {
        path = "processor/preprocessor_config.json";
        hash = "sha256-k1hQYqgNtejKA478dyaj5kEdnblIRy2B1jxjA5k76MU=";
      }
      {
        path = "processor/tokenizer.json";
        hash = "sha256-rrEzB6cazY/oGGHZStVKtonfdzMYgJ7tPL55S0SS2uQ=";
      }
      {
        path = "scheduler/scheduler_config.json";
        hash = "sha256-WJXzoWfBSpZ/6axwxkkkrlrMeXmeBnn9EpB+WUpxPNE=";
      }
      {
        path = "text_encoder/config.json";
        hash = "sha256-YAEzGUn3+Gq215GoCxIkbU+NpRWfoIw+YjaKOfNtY6k=";
      }
    ] ++ hfShardFiles {
      nameTemplate = "model-000{nn}-of-00004.safetensors";
      pathTemplate = "text_encoder/model-000{nn}-of-00004.safetensors";
      shards = [
        "sha256-3eACkbX3+5IBOJUxCj2g3bp4Z0358Q1QXTdSQ9wB/G8="
        "sha256-kEf6zMCm2YSWpS1V8nvhyUqcJZ0eKD++oBKNBUqUjUI="
        "sha256-jFQYdlTAF2tzrnN4W/eR3JoUyd9/tDEAg6CdQgSMtX4="
        "sha256-UxFTKqrq4yWetqeyxgBja+EVmt997TX1NXn30OfUPN0="
      ];
    } ++ [
      {
        path = "text_encoder/model.safetensors.index.json";
        hash = "sha256-hZFGv/jbHWF/yotFelIj7f+WO7cAdrNkXyGJ/gVAoUc=";
      }
      {
        path = "transformer/config.json";
        hash = "sha256-Vq4ygcTmwtGqNlglLRh0iAcYFf15vvFYCLsCBfwaIkE=";
      }
    ] ++ hfShardFiles {
      nameTemplate =
        "diffusion_pytorch_model-000{nn}-of-00002.safetensors";
      pathTemplate =
        "transformer/diffusion_pytorch_model-000{nn}-of-00002.safetensors";
      shards = [
        "sha256-nmvC1kHme/J3iV6od3FBBEo48+23EBvEabKWHdfDa0s="
        "sha256-Oq8jTcvhKFMEeXNYVKNGtePmYoO3wR21b4NrvRwT66o="
      ];
    } ++ [
      {
        path = "transformer/diffusion_pytorch_model.safetensors.index.json";
        hash = "sha256-F5h/ZiOxyBTQ71WhN9mRQrezsEDrG/JBtVdd01r4A6I=";
      }
      {
        path = "vae/config.json";
        hash = "sha256-l4XVJ7J4y4shDp9IqAKNkqQZCWjOfiTI/IXZ0bgva6I=";
      }
      {
        path = "vae/diffusion_pytorch_model.safetensors";
        hash = "sha256-oHobfE7ilmobO9w33ptPmD1Wk35GYZ9wmoC25JBnVBc=";
      }
    ];
  };

  # shared by all Qwen3.8 models (identical tokenizer.json, verified)
  qwen38-tokenizer = fetchHF {
    repo = "Qwen/Qwen3.8-Flash-Next";
    name = "tokenizer.json";
    hash = "sha256-CZf0EMV6H05TsJ5L6PShctkO3ZVkNo+whHAwk3IpufM=";
  };

  qwen35-08b-mtp-q4kxl = fetchHF {
    repo = "unsloth/Qwen3.5-0.8B-MTP-GGUF";
    name = "Qwen3.5-0.8B-UD-Q4_K_XL.gguf";
    hash = "sha256-LanGuoL/59KgG9/r1DV2YlguSKfzbocIZhIHqe3QIvQ=";
  };
  qwen35-35b-a3b-mtp-mxfp4 = fetchHF {
    repo = "unsloth/Qwen3.5-35B-A3B-MTP-GGUF";
    name = "Qwen3.5-35B-A3B-MXFP4_MOE.gguf";
    hash = "sha256-CBEOTHfkBgQCcBtpt3CJlMfrTqFvWWZLf8tTKLn9EK0=";
  };
  qwen36-35b-a3b-mtp-mxfp4 = fetchHF {
    repo = "unsloth/Qwen3.6-35B-A3B-MTP-GGUF";
    name = "Qwen3.6-35B-A3B-MXFP4_MOE.gguf";
    hash = "sha256-4aSSXS6hMldtqpy5gLEQK5cNkZ2JaTa3tuaB71vD0/Y=";
  };
  # 122B variant is sharded; llama.cpp takes path to first shard
  qwen35-122b-a10b-mtp-mxfp4 = fetchHFSharded (rec {
    pname = "qwen35-122b-a10b-mtp-mxfp4";
    repo = "unsloth/Qwen3.5-122B-A10B-MTP-GGUF";
    nameTemplate = "Qwen3.5-122B-A10B-MXFP4_MOE-000{nn}-of-00003.gguf";
    pathTemplate = "MXFP4_MOE/${nameTemplate}";
    shards = [
      "sha256-77QSd0skT1ylaLhY9qgD+pktxZIEi4IeD0edeNwRQQY="
      "sha256-lvs422yZBM1y93dWZ8mZxjC05bgP5F3aNqPeciKhJdM="
      "sha256-x17qzxk4wGGtW84+Wi3bDvm6pKdhwsIz4SfL/pzLtr8="
    ];
  });

  # LFM 2.5 fast small MoE
  lfm25-8b-a1b-ud-q4kxl = fetchHF {
    repo = "unsloth/LFM2.5-8B-A1B-GGUF";
    name = "LFM2.5-8B-A1B-UD-Q4_K_XL.gguf";
    hash = "sha256-7nxekloEzWcoaJWeSNGZtm1ty5+Qr+ZPIZhWGJ6Dsn4=";
  };
  lfm25-tokenizer = fetchHF {
    repo = "LiquidAI/LFM2.5-8B-A1B";
    name = "tokenizer.json";
    hash = "sha256-aVvngCoOS4qBBI8P9eu3/IEaC6WmvmPbsk3rWoEJb0E=";
  };

  # d1-3b decision model
  d1-3b-q4km = fetchHF {
    repo = "LiquidAI/d1-3B-GGUF";
    name = "d1-3B-Q4_K_M.gguf";
    hash = "sha256-Fq/yfqLu/cMrmJf0OFSl0xcMHcjcy5x1aQWvMKTiJAI=";
  };
  d1-3b-mmproj-q80 = fetchHF {  # only for image questions on /v1/systemone
    repo = "LiquidAI/d1-3B-GGUF";
    name = "mmproj-d1-3B-Q8_0.gguf";
    hash = "sha256-JQWSDORkt8VKzYt7dKkxwMZx8G0MiDN2Cy+87rJT6So=";
  };

  # LFM3-Audio-2B: streaming ASR via llama.cpp /v1/realtime
  lfm3-audio-2b-q80 = fetchHF {
    repo = "LiquidAI/LFM3-Audio-2B-GGUF";
    name = "LFM3-Audio-2B-Q8_0.gguf";
    hash = "sha256-1ONpArqPDuezM1lgMKWdZQ+IrHZmC02bpf93w8Ilj8A=";
  };
  lfm3-audio-2b-mmproj-q80 = fetchHF {
    repo = "LiquidAI/LFM3-Audio-2B-GGUF";
    name = "mmproj-LFM3-Audio-2B-Q8_0.gguf";
    hash = "sha256-K2ZIsf1IrxaqCHewWSsUTRUHB4NnPgOKN5/bxR1A42U=";
  };

  zeta_2_1 = fetchHF {
    repo = "mradermacher/zeta-2.1-i1-GGUF";
    name = "zeta-2.1.i1-Q4_K_M.gguf";
    hash = "sha256-IW3bVyKkn5/0myGgUMTbPIAe9vNOS9FwLV20PjMlsHY=";
  };
  zeta_2 = fetchHF {
    repo = "bartowski/zed-industries_zeta-2-GGUF";
    name = "zed-industries_zeta-2-Q4_K_L.gguf";
    hash = "sha256-mUmR9cavkD1Qu7+KjeG4Cs62eIuHcrgWFzswof+OpyU=";
  };
  sweep-v2-7b = fetchHF {
    repo = "henrik3/sweep-next-edit-v2-7B-GGUF";
    name = "q4_k_m.gguf";
    hash = "sha256-sDLxuTCNWvMZrGpIf3nU2OnoPPULg2LJpT7vRI/tIGw=";
  };
  sweep-1_5b = fetchHF {
    repo = "sweepai/sweep-next-edit-1.5B";
    name = "sweep-next-edit-1.5b.q8_0.v2.gguf";
    hash = "sha256-EyHqXl11KeYPl3DGoLOpZfiVQtFs9K5RurJn9qiBUNo=";
  };
  sweep-0_5b = fetchHF {
    repo = "sweepai/sweep-next-edit-0.5B";
    name = "sweep-next-edit-0.5b.q8_0.gguf";
    hash = "sha256-LS9cqFZ2WghtTuPQ3E0wNY6dVi42SA4MdUJA6c9F7WQ=";
  };

  whisper-tiny = fetchHF {
    repo = "ggerganov/whisper.cpp";
    name = "ggml-tiny.bin";
    hash = "sha256-vgfgSOHlma1GNByNKhNWRQl6U4IhZ4t6zdGxkZxuGyE=";
  };
  whisper-base = fetchHF {
    repo = "ggerganov/whisper.cpp";
    name = "ggml-base.bin";
    hash = "sha256-YO1bw90U7qhWST0zQ0m0BXgt3K8AKNS130CINF+6Lv4=";
  };
  whisper-large = fetchHF {
    repo = "ggerganov/whisper.cpp";
    name = "ggml-large-v3.bin";
    hash = "sha256-ZNGCtEC5jVIDxPm9VBVE2ExgUZbE97hF36EfsjWU0eI=";
  };
  whisper-large-turbo = fetchHF {
    repo = "ggerganov/whisper.cpp";
    name = "ggml-large-v3-turbo.bin";
    hash = "sha256-H8cPd0046xaZk6w5Huo1fvR8iHV+9y7llDh5t+jivGk=";
  };
  whisper-distil-large-v35 = fetchHF {  # uses 1986MiB VRAM with CUDA
    repo = "distil-whisper/distil-large-v3.5-ggml";
    name = "ggml-model.bin";
    hash = "sha256-7CSYkZtJjF9rAAQa20VlASSzzZ8m9UX/+o9dEcKNzyY=";
  };
  whisper-large-turbo-q8_0 = fetchHF {  # uses 1382MiB VRAM with CUDA
    repo = "ggerganov/whisper.cpp";
    name = "ggml-large-v3-turbo-q8_0.bin";
    hash = "sha256-MX62nBFnPJ3h4fDUWbJTmZgE7HGsTCPBfs9fviTiWaE=";
  };
  whisper-large-q5_0 = fetchHF {
    repo = "ggerganov/whisper.cpp";
    name = "ggml-large-v3-q5_0.bin";
    hash = "sha256-11eV7P8/g7X6qJ0ZAGBK2MeAq9Vzn65AbeGfI+zZitE=";
  };

}
