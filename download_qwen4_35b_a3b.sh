#!/usr/bin/env bash
set -euo pipefail

MODEL_DIR="${MODEL_DIR:-$HOME/.local/share/qwen4}"
BASE_URL='https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/main/UD-Q4_K_M'
mkdir -p "$MODEL_DIR"

download_verify() {
  local file="$1" expected_size="$2" expected_sha="$3"
  local final="$MODEL_DIR/$file"
  local part="$final.part"

  if [[ ! -f "$final" ]] || [[ $(stat -c %s "$final") -ne "$expected_size" ]]; then
    curl -fL --retry 5 --retry-delay 5 -C - -o "$part" "$BASE_URL/$file"
    if [[ $(stat -c %s "$part") -ne "$expected_size" ]]; then
      printf 'Download incomplete; rerun to resume: %s\n' "$part" >&2
      exit 1
    fi
    mv "$part" "$final"
  fi

  printf '%s  %s\n' "$expected_sha" "$final" | sha256sum -c -
}

download_verify \
  'Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf' \
  23664328800 \
  d37d19099ff3c2eebc58c0bea9e0919fb4a1a4697d61e6081660762489b5f433

download_verify \
  'Qwen4-35B-A3B-UD-Q4_K_M-00002-of-00002.gguf' \
  11520258240 \
  419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4

printf 'Qwen4 model ready in %s\n' "$MODEL_DIR"
