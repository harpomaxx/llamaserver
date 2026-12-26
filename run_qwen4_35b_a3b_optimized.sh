#!/usr/bin/env bash
set -euo pipefail

LLAMA_SERVER="${LLAMA_SERVER:-$HOME/.local/opt/llama.cpp-qwen4/build-cuda/bin/llama-server}"
MODEL_DIR="${MODEL_DIR:-$HOME/.local/share/qwen4}"
MODEL_PATH="${MODEL_PATH:-$MODEL_DIR/Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf}"
PLE_PATH="${PLE_PATH:-$MODEL_DIR/Qwen4-35B-A3B-UD-Q4_K_M-00002-of-00002.gguf}"

# Quality/long-context defaults for the 12 GiB TITAN V and 32 GiB system RAM.
# Qwen4 has 40 routed MoE layers. Keep their backing weights in RAM and use a
# GPU-resident expert cache so frequently selected experts benefit from HBM2.
CTX_SIZE="${CTX_SIZE:-524288}"
N_CPU_MOE="${N_CPU_MOE:-40}"
GPU_LAYERS="${GPU_LAYERS:-99}"
MOE_CACHE_MIB="${MOE_CACHE_MIB:-2048}"
MOE_CACHE_CPU_SHARE="${MOE_CACHE_CPU_SHARE:-0.90}"
CACHE_TYPE_K="${CACHE_TYPE_K:-q4_0}"
CACHE_TYPE_V="${CACHE_TYPE_V:-q4_0}"

# Qwen4's built-in MTP is disabled by default for stability. Current llama.cpp
# builds have reported long-generation crashes in the qwen4exp MTP replay path.
# It does not improve answer quality; opt in only for short A/B benchmarks.
ENABLE_MTP="${ENABLE_MTP:-0}"
SPEC_DRAFT_N_MAX="${SPEC_DRAFT_N_MAX:-2}"

PORT="${PORT:-8081}"
API_KEY_FILE="${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}"
SERVER_TIMEOUT="${SERVER_TIMEOUT:-600}"
THREADS="${THREADS:-8}"
THREADS_BATCH="${THREADS_BATCH:-16}"
BATCH_SIZE="${BATCH_SIZE:-2048}"
UBATCH_SIZE="${UBATCH_SIZE:-256}"
REASONING_EFFORT="${REASONING_EFFORT:-high}"
MODEL_ALIAS="${MODEL_ALIAS:-Qwen4-35B-A3B}"

if [[ ! -x "$LLAMA_SERVER" ]]; then
  printf 'Qwen4 llama-server is missing or not executable: %s\n' "$LLAMA_SERVER" >&2
  exit 1
fi
# Newer llama.cpp server builds use shared libraries beside the executable.
export LD_LIBRARY_PATH="$(dirname "$LLAMA_SERVER")${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
if [[ ! -r "$MODEL_PATH" ]] || [[ $(stat -c %s "$MODEL_PATH") -ne 23664328800 ]]; then
  printf 'Qwen4 main Q4_K_M shard is missing or incomplete: %s\n' "$MODEL_PATH" >&2
  exit 1
fi
if [[ ! -r "$PLE_PATH" ]] || [[ $(stat -c %s "$PLE_PATH") -ne 11520258240 ]]; then
  printf 'Qwen4 Engram/PLE shard is missing or incomplete: %s\n' "$PLE_PATH" >&2
  exit 1
fi

API_KEY_ARGS=()
if [[ -n "$API_KEY_FILE" ]]; then
  if [[ ! -r "$API_KEY_FILE" ]]; then
    printf 'API key file is not readable: %s\n' "$API_KEY_FILE" >&2
    exit 1
  fi
  API_KEY_ARGS+=(--api-key-file "$API_KEY_FILE")
fi

MTP_ARGS=()
if [[ "$ENABLE_MTP" == "1" ]]; then
  MTP_ARGS+=(--spec-type draft-mtp --spec-draft-n-max "$SPEC_DRAFT_N_MAX")
fi

exec "$LLAMA_SERVER" \
  -m "$MODEL_PATH" \
  --load-mode mmap \
  --lazy-mode on \
  -ot 'per_layer_token_embd=CPU' \
  --n-cpu-moe "$N_CPU_MOE" \
  --moe-cache-mib "$MOE_CACHE_MIB" \
  --moe-cache-cpu-share "$MOE_CACHE_CPU_SHARE" \
  -ngl "$GPU_LAYERS" \
  -np 1 \
  -fa on \
  -ctk "$CACHE_TYPE_K" -ctv "$CACHE_TYPE_V" \
  -c "$CTX_SIZE" \
  --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0.0 \
  --jinja --reasoning auto --reasoning-effort "$REASONING_EFFORT" \
  --no-reasoning-preserve \
  --no-mmproj \
  "${MTP_ARGS[@]}" \
  -ctkd q4_0 -ctvd q4_0 \
  -t "$THREADS" -tb "$THREADS_BATCH" \
  -b "$BATCH_SIZE" -ub "$UBATCH_SIZE" \
  --host 0.0.0.0 --port "$PORT" --timeout "$SERVER_TIMEOUT" \
  "${API_KEY_ARGS[@]}" \
  -a "$MODEL_ALIAS"
