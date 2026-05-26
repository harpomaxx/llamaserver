#!/usr/bin/env bash
set -euo pipefail

LLAMA_SERVER="${LLAMA_SERVER:-/home/harpo/.unsloth/llama.cpp/build-cuda/bin/llama-server}"
HF_REPO="${HF_REPO:-unsloth/Qwen3.6-35B-A3B-GGUF}"
HF_FILE="${HF_FILE:-Qwen3.6-35B-A3B-UD-Q4_K_M.gguf}"

# TITAN V has 12 GB VRAM. Increase this if you hit CUDA OOM; decrease it if
# you have VRAM headroom and want more MoE on GPU.
N_CPU_MOE="${N_CPU_MOE:-30}"
CTX_SIZE="${CTX_SIZE:-131072}"
PORT="${PORT:-8081}"
API_KEY_FILE="${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}"
# llama.cpp server request timeout in seconds. Large context compaction prompts
# can spend several minutes in prompt processing before producing a token.
SERVER_TIMEOUT="${SERVER_TIMEOUT:-600}"
ENABLE_MTP="${ENABLE_MTP:-0}"
SPEC_DRAFT_N_MAX="${SPEC_DRAFT_N_MAX:-2}"

# Set to 1 to disable CUDA Graphs. This can reduce graph-related VRAM growth
# or fragmentation on tight-memory GPUs, at the cost of some generation speed.
export GGML_CUDA_DISABLE_GRAPHS="${GGML_CUDA_DISABLE_GRAPHS:-0}"

MTP_ARGS=()
if [[ "$ENABLE_MTP" == "1" ]]; then
  MTP_ARGS+=(--spec-type draft-mtp --spec-draft-n-max "$SPEC_DRAFT_N_MAX")
fi

API_KEY_ARGS=()
if [[ -n "$API_KEY_FILE" ]]; then
  if [[ ! -r "$API_KEY_FILE" ]]; then
    printf 'API key file is not readable: %s\n' "$API_KEY_FILE" >&2
    exit 1
  fi
  API_KEY_ARGS+=(--api-key-file "$API_KEY_FILE")
fi

exec "$LLAMA_SERVER" \
  -hf "$HF_REPO" \
  --hf-file "$HF_FILE" \
  --n-cpu-moe "$N_CPU_MOE" \
  -ngl 99 \
  -np 1 \
  -fa on \
  -ctk q8_0 \
  -ctv q8_0 \
  -c "$CTX_SIZE" \
  --temp 0.6 \
  --top-p 0.95 \
  --top-k 20 \
  --min-p 0.0 \
  --presence-penalty 0.0 \
  --repeat-penalty 1.0 \
  --reasoning-budget 8192 \
  --reasoning-budget-message "Okay, enough thinking no more waiting. Let's just jump to it." \
  --jinja \
  --chat-template-kwargs '{"preserve_thinking":false}' \
  --cache-reuse 512 \
  --no-mmproj \
  "${MTP_ARGS[@]}" \
  -t 8 \
  -tb 16 \
  -b 4096 \
  -ub 512 \
  --no-mmap \
  --mlock \
  --host 0.0.0.0 \
  --port "$PORT" \
  --timeout "$SERVER_TIMEOUT" \
  "${API_KEY_ARGS[@]}" \
  -a "Qwen3.6-35B-A3B" \
  --verbose
