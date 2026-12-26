#!/usr/bin/env bash
set -euo pipefail

LLAMA_SERVER="${LLAMA_SERVER:-$HOME/.local/opt/llama.cpp-lfm/build-cuda/bin/llama-server}"
MODEL_PATH="${MODEL_PATH:-$HOME/CEPH/LLM-models/LFM2.5-24B-A2B/LFM2.5-24B-A2B-QAD-Q4_0.gguf}"

# LFM2.5-24B-A2B has 40 blocks. Keep its MoE expert weights on the CPU while
# offloading the remaining tensors to the 12 GB TITAN V. Override these values
# when benchmarking a different CPU/GPU split.
N_CPU_MOE="${N_CPU_MOE:-16}"
GPU_LAYERS="${GPU_LAYERS:-99}"
CTX_SIZE="${CTX_SIZE:-131072}"
PORT="${PORT:-8081}"
API_KEY_FILE="${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}"
SERVER_TIMEOUT="${SERVER_TIMEOUT:-600}"
PRESERVE_THINKING="${PRESERVE_THINKING:-false}"

if [[ ! -x "$LLAMA_SERVER" ]]; then
  printf 'LFM llama-server is missing or not executable: %s\n' "$LLAMA_SERVER" >&2
  exit 1
fi

if [[ ! -r "$MODEL_PATH" ]]; then
  printf 'LFM model is missing or not readable: %s\n' "$MODEL_PATH" >&2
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

case "$PRESERVE_THINKING" in
  true|false) ;;
  *)
    printf 'PRESERVE_THINKING must be true or false, got: %s\n' "$PRESERVE_THINKING" >&2
    exit 2
    ;;
esac

exec "$LLAMA_SERVER" \
  -m "$MODEL_PATH" \
  --n-cpu-moe "$N_CPU_MOE" \
  -ngl "$GPU_LAYERS" \
  -np 1 \
  -fa on \
  -ctk q8_0 \
  -ctv q8_0 \
  -c "$CTX_SIZE" \
  --temp 0.1 \
  --top-p 0.95 \
  --top-k 50 \
  --repeat-penalty 1.05 \
  --jinja \
  --chat-template-kwargs "{\"preserve_thinking\":$PRESERVE_THINKING}" \
  -t 8 \
  -tb 16 \
  -b 2048 \
  -ub 512 \
  --load-mode none \
  --host 0.0.0.0 \
  --port "$PORT" \
  --timeout "$SERVER_TIMEOUT" \
  "${API_KEY_ARGS[@]}" \
  -a "LFM2.5-24B-A2B" \
  --verbose
