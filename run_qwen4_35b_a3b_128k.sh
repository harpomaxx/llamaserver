#!/usr/bin/env bash
set -euo pipefail

# Daily coding profile for the TITAN V: preserve the quality-oriented Q4_K_M
# model, use higher-fidelity Q8 KV, and spend the VRAM saved by the 128K
# context on a larger GPU expert cache and prompt micro-batch.
export CTX_SIZE="${CTX_SIZE:-131072}"
export CACHE_TYPE_K="${CACHE_TYPE_K:-q8_0}"
export CACHE_TYPE_V="${CACHE_TYPE_V:-q8_0}"
export MOE_CACHE_MIB="${MOE_CACHE_MIB:-5120}"
export MOE_CACHE_CPU_SHARE="${MOE_CACHE_CPU_SHARE:-0.90}"
export BATCH_SIZE="${BATCH_SIZE:-2048}"
export UBATCH_SIZE="${UBATCH_SIZE:-512}"
export ENABLE_MTP="${ENABLE_MTP:-0}"
export REASONING_EFFORT="${REASONING_EFFORT:-high}"
export MODEL_ALIAS="${MODEL_ALIAS:-Qwen4-35B-A3B-128K}"

exec "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/run_qwen4_35b_a3b_optimized.sh"
