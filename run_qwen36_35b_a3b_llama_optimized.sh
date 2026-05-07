#!/usr/bin/env bash
set -euo pipefail

LLAMA_SERVER="/home/harpo/.unsloth/llama.cpp/build-cuda/bin/llama-server"
HF_REPO="unsloth/Qwen3.6-35B-A3B-GGUF"
HF_FILE="Qwen3.6-35B-A3B-UD-Q4_K_M.gguf"

# TITAN V has 12 GB VRAM. Increase this if you hit CUDA OOM; decrease it if
# you have VRAM headroom and want more MoE on GPU.
N_CPU_MOE="${N_CPU_MOE:-30}"
CTX_SIZE="${CTX_SIZE:-131072}"
PORT="${PORT:-8081}"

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
  --chat-template-kwargs '{"preserve_thinking":true}' \
  --cache-reuse 512 \
  -t 8 \
  -tb 16 \
  -b 4096 \
  -ub 512 \
  --no-mmap \
  --mlock \
  --host 0.0.0.0 \
  --port "$PORT" \
  -a "Qwen3.6-35B-A3B"
