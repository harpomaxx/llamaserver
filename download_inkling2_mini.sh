#!/usr/bin/env bash
set -euo pipefail

MODEL_DIR="$HOME/CEPH/LLM-models/Inkling-2-Mini"
MODEL="$MODEL_DIR/Inkling-2-Mini-IQ4_NL.gguf"
EXPECTED_SIZE=17627940768
EXPECTED_SHA=cbdf3fa9dc50a4124977980f37da4f1fa764b0cfe800d275cd43d26ce2a81af4
URL='https://huggingface.co/ggml-org/Inkling-2-Mini-GGUF/resolve/main/Inkling-2-Mini-IQ4_NL.gguf'
mkdir -p "$MODEL_DIR"
if [[ -f "$MODEL" ]]; then
  [[ $(stat -c %s "$MODEL") -eq $EXPECTED_SIZE ]] || { echo 'Existing model has wrong size' >&2; exit 1; }
  echo "$EXPECTED_SHA  $MODEL" | sha256sum -c -
  exit 0
fi
curl -fL --retry 3 -C - --output "$MODEL.part" "$URL"
[[ $(stat -c %s "$MODEL.part") -eq $EXPECTED_SIZE ]] || { echo 'Download incomplete; rerun to resume' >&2; exit 1; }
echo "$EXPECTED_SHA  $MODEL.part" | sha256sum -c -
mv "$MODEL.part" "$MODEL"
echo "Model ready: $MODEL"
