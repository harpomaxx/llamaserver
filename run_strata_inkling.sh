#!/usr/bin/env bash
set -euo pipefail

STRATA_BIN="${STRATA_BIN:-$HOME/.local/bin/strata}"
STRATA_MODEL="${STRATA_MODEL:-SQ-15}"
STRATA_CONTEXT="${STRATA_CONTEXT:-128k}"
STRATA_KV="${STRATA_KV:-k8v4}"
STRATA_DRAFTING="${STRATA_DRAFTING:-auto}"
STRATA_TUNE="${STRATA_TUNE:-skip}"
STRATA_DATA_DIR="${STRATA_DATA_DIR:-$HOME/CEPH/LLM-models/Strata}"
STRATA_PRESET="${STRATA_PRESET:-Inkling-Strata-128K}"
PORT="${PORT:-8081}"
API_KEY_FILE="${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}"

if [[ ! -x "$STRATA_BIN" ]]; then
  printf 'Strata is missing or not executable: %s\n' "$STRATA_BIN" >&2
  exit 1
fi
if [[ ! -r "$API_KEY_FILE" ]]; then
  printf 'API key file is not readable: %s\n' "$API_KEY_FILE" >&2
  exit 1
fi
mkdir -p "$STRATA_DATA_DIR"

# Avoid exposing the actual key in the process command or manager logs.
export LLAMASERVER_STRATA_API_KEY
LLAMASERVER_STRATA_API_KEY="$(head -n 1 "$API_KEY_FILE")"
if [[ -z "$LLAMASERVER_STRATA_API_KEY" ]]; then
  printf 'API key file contains no key: %s\n' "$API_KEY_FILE" >&2
  exit 1
fi

started=false
cleanup() {
  local rc=$?
  trap - EXIT TERM INT
  if [[ "$started" == true ]]; then
    "$STRATA_BIN" launch --preset "$STRATA_PRESET" --stop --output human || true
  fi
  exit "$rc"
}
trap cleanup EXIT TERM INT

"$STRATA_BIN" launch \
  --family inkling-2-mini \
  --model "$STRATA_MODEL" \
  --data-dir "$STRATA_DATA_DIR" \
  --context "$STRATA_CONTEXT" \
  --kv "$STRATA_KV" \
  --vision off \
  --parallel 1 \
  --drafting "$STRATA_DRAFTING" \
  --backend nvidia \
  --gpu 0 \
  --tune "$STRATA_TUNE" \
  --access lan \
  --port "$PORT" \
  --api-key-env LLAMASERVER_STRATA_API_KEY \
  --save-preset "$STRATA_PRESET" \
  --yes --no-tui --output human
started=true

# Strata daemonizes its engine. Keep this supervisor alive so llamaserver.sh can
# use its PID and can stop Strata reliably through the EXIT/TERM trap.
while "$STRATA_BIN" launch --preset "$STRATA_PRESET" --status --output json | \
  python3 -c 'import json,sys; d=json.loads(sys.stdin.readline()); raise SystemExit(0 if d.get("running") else 1)'
do
  sleep 5
done

printf 'Strata stopped outside the manager; supervisor exiting.\n' >&2
