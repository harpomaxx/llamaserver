#!/usr/bin/env bash
set -euo pipefail

LLAMA_SERVER="${LLAMA_SERVER:-$HOME/.local/opt/llama.cpp-twil/build-cuda/bin/llama-server}"
MODEL_PATH="${MODEL_PATH:-$HOME/CEPH/LLM-models/TwIL-8B/TwIL-8B-Q4_K_M-balanced.gguf}"

# Use a 64K context so requests can combine up to roughly 32K input tokens with
# the model card's recommended 32K reasoning/output budget. The native 131K
# context does not fit alongside the model on a 12 GB TITAN V with Q8 KV cache.
# Set max_tokens in each client request; llama-server does not need a global
# generation limit here.
GPU_LAYERS="${GPU_LAYERS:-99}"
CTX_SIZE="${CTX_SIZE:-65536}"
PORT="${PORT:-8081}"
API_KEY_FILE="${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}"
SERVER_TIMEOUT="${SERVER_TIMEOUT:-600}"
ENABLE_THINKING="${ENABLE_THINKING:-true}"

if [[ ! -x "$LLAMA_SERVER" ]]; then
  printf 'TwIL llama-server is missing or not executable: %s\n' "$LLAMA_SERVER" >&2
  exit 1
fi

if [[ ! -r "$MODEL_PATH" ]]; then
  printf 'TwIL model is missing or not readable: %s\n' "$MODEL_PATH" >&2
  exit 1
fi

case "$ENABLE_THINKING" in
  true|false) ;;
  *)
    printf 'ENABLE_THINKING must be true or false, got: %s\n' "$ENABLE_THINKING" >&2
    exit 2
    ;;
esac

API_KEY_ARGS=()
if [[ -n "$API_KEY_FILE" ]]; then
  if [[ ! -r "$API_KEY_FILE" ]]; then
    printf 'API key file is not readable: %s\n' "$API_KEY_FILE" >&2
    exit 1
  fi
  API_KEY_ARGS+=(--api-key-file "$API_KEY_FILE")
fi

exec "$LLAMA_SERVER" \
  -m "$MODEL_PATH" \
  -ngl "$GPU_LAYERS" \
  -np 1 \
  -fa on \
  -ctk q8_0 \
  -ctv q8_0 \
  -c "$CTX_SIZE" \
  --temp 1.0 \
  --top-p 0.95 \
  --jinja \
  --chat-template-kwargs "{\"enable_thinking\":$ENABLE_THINKING}" \
  -t 8 \
  -tb 16 \
  -b 2048 \
  -ub 512 \
  --no-mmap \
  --host 0.0.0.0 \
  --port "$PORT" \
  --timeout "$SERVER_TIMEOUT" \
  "${API_KEY_ARGS[@]}" \
  -a "TwIL-8B" \
  --verbose
