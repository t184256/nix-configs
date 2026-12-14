# File manifest for the Qwen3.8-27B INT8 (W8A16, group-128 symmetric)
# checkpoint bpx03/Qwen3.8-27B-INT8-QEngine served by hosts/plum/qengine,
# plus the syvai DFlash2 drafter it speculates with.
#
# Hash provenance: LFS entries (model weights, token_rank.bin, tokenizer.json)
# were cross-checked via `nix run .#nixpkgs.nix-hf-hash` (HF's x-linked ETag /
# downloaded content); plain text files likewise went through it after an
# earlier hand-made pipeline produced wrong values for them. Regenerate with:
#   nix run .#nixpkgs.nix-hf-hash -- <repo> <file>
# (or curl -L: these repos are Xet-backed, so an unfollowed /resolve/ request
#  hands back a ~125 b "Found. Redirecting to" stub whose hash is useless)
#
# Previous manifest (Qwen4-35B-A3B + its RadixArk drafter) is two commits back
# in git history; restore it from there for rollback.

{
  qwen38 = {
    "config.json" = "sha256-Vpxk0mAstBLhPOV4yDQivGXY+RcCImTVpGY9isY8XOg=";
    "chat_template.jinja" = "sha256-w8+eNKv0+eNsLXIWWqnBMtPipyW2wlhqqjqK+deoEEE=";
    "generation_config.json" = "sha256-bvcNZnDyTwOpBBckx2Y+8mvB5njRD3nJP+EcGSuhS30=";
    "merges.txt" = "sha256-qdNW173x70lJ4+dI6VuOEK2dTi6Djt3Digp7a5TR240=";
    "model.safetensors" = "sha256-c/Gv058xmD0T5Gkul6/3dY6wJ97XltB+VebsoGNsTyY=";
    "model_mtp.safetensors" = "sha256-rsKOiunAp13Cvz6pQgCS1+zsShSs6MJoyYEZsV9L3S8=";
    "preprocessor_config.json" = "sha256-JyJUUKycZSmHLuGST8sJYv9WNINPgXBA9EQRgRb05RY=";
    "processor_config.json" = "sha256-v7wkr1mj5zqc0GU7jUrnWN+uxOPmwV37HGyO6NVoPIU=";
    "token_rank.bin" = "sha256-Ou+OhZjhB9MjoImvpqzWHfw5IbctTb1CEDdR2FhICIU=";
    "tokenizer.json" = "sha256-BrlQk1LSr1A4GrIkfgg7gNMtXAq6kcJyyp/3Kbag5SM=";
    "tokenizer_config.json" = "sha256-X3qg2BAADEoJQLNcjxblbDQ5Jg/MwToyGCbrw8zyUB8";
    "video_preprocessor_config.json" = "sha256-d2ivJ8H6+pzJARwdwgBn4D+JFeA7Y1BFUOEdUGaYbRM=";
    "vocab.json" = "sha256-zpm0yymD0RiAbOCot3ejWwk+IAClA+veJYUyhMnfoAM=";
  };

  # syvai/Qwen3.8-27B-DFlash2-W4A16, the drafter this engine reaches for by
  # itself when the checkpoint dir has no dflash2/ next to it: left alone, it
  # stalls boot on QE_FETCH_WAIT_S (120 s) trying to pull it off HF, which the
  # qengine slice's IPAddressAllow never lets finish. Mounting it here makes
  # the fetch moot and turns MTP-only drafts into DFlash2 ones.
  # Pinned to revision 4d30ec736ffc6b8688dc2ae2b502d9b48bdec279, the very rev
  # in that URL (main carries the same blobs as of this writing).
  dflash2 = {
    "config.json" = "sha256-YdYnb+jXYpUjLLAtJsuw0pwlVlkR9QRB53nIjJIgxVY=";
    "model.safetensors" = "sha256-7CaZbmoHRate24VxFyIM4eIZrVJPcebhSbcDgElH2Oc=";
  };
}
