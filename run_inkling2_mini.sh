#!/usr/bin/env bash
set -euo pipefail

# Upstream/mainline GGUF layout (not the Unsloth-specific root GGUF layout).
# ggml-org's imatrix-calibrated IQ4_NL keeps non-expert weights at Q8_0.
# CPU MoE offload keeps the 12 GiB TITAN V below its VRAM limit.
# This build is independent of the known-good Qwen build.
LLAMA_SERVER="${LLAMA_SERVER:-$HOME/.local/opt/llama.cpp-inkling/build-cuda-latest/bin/llama-server}"
MODEL_PATH="${MODEL_PATH:-$HOME/CEPH/LLM-models/Inkling-2-Mini/Inkling-2-Mini-IQ4_NL.gguf}"
N_CPU_MOE="${N_CPU_MOE:-12}"
# Keep GPU layers unset by default. Fit is disabled with CPU expert overrides
# on this llama.cpp version, so use N_CPU_MOE to manage GPU memory.
GPU_LAYERS="${GPU_LAYERS:-}"
CTX_SIZE="${CTX_SIZE:-65536}"
PORT="${PORT:-8081}"
API_KEY_FILE="${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}"
SERVER_TIMEOUT="${SERVER_TIMEOUT:-600}"
CACHE_TYPE_K="${CACHE_TYPE_K:-q4_0}"
CACHE_TYPE_V="${CACHE_TYPE_V:-q4_0}"
THREADS="${THREADS:-8}"
THREADS_BATCH="${THREADS_BATCH:-16}"

if [[ ! -x "$LLAMA_SERVER" ]]; then
  printf 'Inkling llama-server not executable: %s\n' "$LLAMA_SERVER" >&2
  exit 1
fi
if [[ ! -r "$MODEL_PATH" ]] || [[ $(stat -c %s "$MODEL_PATH") -ne 17627940768 ]]; then
  printf 'Inkling IQ4_NL model missing or incomplete: %s (expected 17627940768 bytes)\n' "$MODEL_PATH" >&2
  exit 1
fi

API_KEY_ARGS=()
if [[ -n "$API_KEY_FILE" ]]; then
  if [[ ! -r "$API_KEY_FILE" ]]; then
    printf 'API key file not readable: %s\n' "$API_KEY_FILE" >&2
    exit 1
  fi
  API_KEY_ARGS+=(--api-key-file "$API_KEY_FILE")
fi

GPU_LAYER_ARGS=()
if [[ -n "$GPU_LAYERS" ]]; then
  GPU_LAYER_ARGS+=(-ngl "$GPU_LAYERS")
fi

exec "$LLAMA_SERVER" \
  -m "$MODEL_PATH" \
  --n-cpu-moe "$N_CPU_MOE" \
  "${GPU_LAYER_ARGS[@]}" \
  --fit off --no-op-offload \
  -np 1 \
  -fa auto \
  -ctk "$CACHE_TYPE_K" -ctv "$CACHE_TYPE_V" \
  -c "$CTX_SIZE" \
  --temp 1.0 --top-p 1.0 --top-k 0 --min-p 0.0 \
  --jinja --no-mmproj \
  -t "$THREADS" -tb "$THREADS_BATCH" -b 128 -ub 32 \
  --host 0.0.0.0 --port "$PORT" --timeout "$SERVER_TIMEOUT" \
  "${API_KEY_ARGS[@]}" \
  -a 'Inkling-2-Mini'
