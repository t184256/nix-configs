#!/bin/bash
# Apply the Ampere (sm_86) changes of peaster/inkling-2-mini-vllm-2x3090 to
# the vllm/vllm-openai:inkling-2-mini image at container start, the way the
# sglang setup applies hicache-cap.patch:
#
#   * swap the Blackwell-only _C / _moe_C extensions for general-arch
#     builds (the per-commit wheel of the base image's vLLM commit)
#   * the five anchored source edits (patches/apply_sm86_patch.py)
#   * the sm_86 tuning patch (patches/sm86-tune.diff, fuzz 0)
#   * effort-budget.diff: per-level thinking budgets for the named
#     reasoning_effort levels (fuzz 0)
#   * build _inkling_sm80_cuda.so (csrc/build.sh; needs nvcc, in-image),
#     cached under a key of image+sm86 so it compiles once per pin
#   * prebuild the nvlink all-gather extension (tp2_nvlink.prebuild),
#     ninja-cached by load_inline under TORCH_EXTENSIONS_DIR
#   * py_compile of every file the patches report touching as a quick check
#   * Jrod's 4 DFlash2 fixes (eagle3_utils, dflash/utils, qwen3_dflash,
#     qwen3_dflash2; patches/apply_dflash2_patches.py)
#
# Idempotent via a marker file, so a systemd restart of the same container
# does not re-apply. All inputs are mounted from the store; no network.
#
# usage: patch.sh <site-packages dir> <sm86 dir>

set -Eeuo pipefail; shopt -s inherit_errexit

site=$1
sm86=$2

[ -f "$site/.sm86-patched" ] && exit 0
[ -d "$site/vllm/models/inkling2" ] || {
    echo "no inkling2 model in $site" >&2
    exit 1
}

expected=0.1.dev25855+g7cb5dae22.cu130
installed=$(python3 -c \
  'import importlib.metadata; print(importlib.metadata.version("vllm"))')
if [ "$installed" != "$expected" ]; then
    echo "vllm $installed != $expected (kernels matched against that build)" >&2
    exit 1
fi

for lib in _C_stable_libtorch.abi3.so _moe_C_stable_libtorch.abi3.so; do
    [ -f "$site/vllm/$lib" ] || {
        echo "missing $site/vllm/$lib" >&2
        exit 1
    }
    if ! cmp -s "$sm86/libs/$lib" "$site/vllm/$lib"; then
        [ -f "$site/vllm/$lib.orig" ] ||
            cp -p "$site/vllm/$lib" "$site/vllm/$lib.orig"
        cp "$sm86/libs/$lib" "$site/vllm/$lib"
        echo "replaced vllm/$lib"
    fi
done

install -m 0644 "$sm86/patches/draft_vocab_rank.json" \
    "$site/vllm/models/inkling2/draft_vocab_rank.json"

touched=$(mktemp)
trap 'rm -f "$touched"' EXIT

python3 "$sm86/patches/apply_sm86_patch.py" "$site" \
    | sed -nE 's/^patched: (.*\.py)$/\1/p' >"$touched"
{
    patch -p1 --fuzz=0 -d "$site" < "$sm86/patches/sm86-tune.diff"
    patch -p1 --fuzz=0 -d "$site" < "$sm86/patches/effort-budget.diff"
} | sed -nE 's/^patching file (.*\.py)$/\1/p' >>"$touched"

while read -r f; do
    [ -f "$site/$f" ] || { echo "missing $f (reported patched)" >&2; exit 1; }
    python3 -m py_compile "$site/$f"
done < <(sort -u "$touched")

# Jrod's four DFlash2 fixes.
python3 "$sm86/patches/apply_dflash2_patches.py" --in-place "$site/vllm"

# _inkling_sm80_cuda: compile once per key, then reuse.
# SM86_EXT_DIR is the keyed subdir of the persisted /var/cache/vllm-exts mount;
# tp2_nvlink prebuild below needs no such gate because load_inline
# ninja-caches under TORCH_EXTENSIONS_DIR, which sits in the same tree.
sm80="$site/vllm/models/inkling2/_sm80"
extdir="${SM86_EXT_DIR:-$sm80}"
if [ "$extdir" != "$sm80" ] \
    && ls "$extdir"/_inkling_sm80_cuda*.so >/dev/null 2>&1; then
    cp -p "$extdir"/_inkling_sm80_cuda*.so "$sm80/"
    echo "sm86: reused cached _inkling_sm80_cuda (${SM86_EXT_DIR##*/})"
else
    OUT_DIR="$extdir" bash "$sm86/csrc/build.sh"
    if [ "$extdir" != "$sm80" ]; then
        cp -p "$extdir"/_inkling_sm80_cuda*.so "$sm80/"
    fi
fi

python3 - <<'PY'
import vllm.distributed.device_communicators.tp2_nvlink as m
m.prebuild("8.6")
PY

touch "$site/.sm86-patched"
echo "sm86: patched and built"
