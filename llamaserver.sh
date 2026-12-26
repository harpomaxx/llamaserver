#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

PROFILE="qwen"
if [[ "${1:-}" == "qwen" || "${1:-}" == "qwen4" || "${1:-}" == "qwen4-128" || "${1:-}" == "lfm" || "${1:-}" == "twil" || "${1:-}" == "inkling" || "${1:-}" == "strata" ]]; then
  PROFILE="$1"
  shift
fi
COMMAND="${1:-}"

case "$PROFILE" in
  qwen)
    DEFAULT_SERVER_SCRIPT="$SCRIPT_DIR/run_qwen36_35b_a3b_llama_optimized.sh"
    DEFAULT_STATE_DIR="$HOME/.cache/qwen36-manager"
    OTHER_PROFILES=(qwen4 qwen4-128 lfm twil inkling strata)
    OTHER_STATE_DIRS=("$HOME/.cache/qwen4-manager" "$HOME/.cache/qwen4-128-manager" "$HOME/.cache/lfm25-manager" "$HOME/.cache/twil8-manager" "$HOME/.cache/inkling2-manager" "$HOME/.cache/strata-inkling-manager")
    ;;
  qwen4)
    DEFAULT_SERVER_SCRIPT="$SCRIPT_DIR/run_qwen4_35b_a3b_optimized.sh"
    DEFAULT_STATE_DIR="$HOME/.cache/qwen4-manager"
    OTHER_PROFILES=(qwen qwen4-128 lfm twil inkling strata)
    OTHER_STATE_DIRS=("$HOME/.cache/qwen36-manager" "$HOME/.cache/qwen4-128-manager" "$HOME/.cache/lfm25-manager" "$HOME/.cache/twil8-manager" "$HOME/.cache/inkling2-manager" "$HOME/.cache/strata-inkling-manager")
    ;;
  qwen4-128)
    DEFAULT_SERVER_SCRIPT="$SCRIPT_DIR/run_qwen4_35b_a3b_128k.sh"
    DEFAULT_STATE_DIR="$HOME/.cache/qwen4-128-manager"
    OTHER_PROFILES=(qwen qwen4 lfm twil inkling strata)
    OTHER_STATE_DIRS=("$HOME/.cache/qwen36-manager" "$HOME/.cache/qwen4-manager" "$HOME/.cache/lfm25-manager" "$HOME/.cache/twil8-manager" "$HOME/.cache/inkling2-manager" "$HOME/.cache/strata-inkling-manager")
    ;;
  lfm)
    DEFAULT_SERVER_SCRIPT="$SCRIPT_DIR/run_lfm25_24b_a2b_optimized.sh"
    DEFAULT_STATE_DIR="$HOME/.cache/lfm25-manager"
    OTHER_PROFILES=(qwen qwen4 qwen4-128 twil inkling strata)
    OTHER_STATE_DIRS=("$HOME/.cache/qwen36-manager" "$HOME/.cache/qwen4-manager" "$HOME/.cache/qwen4-128-manager" "$HOME/.cache/twil8-manager" "$HOME/.cache/inkling2-manager" "$HOME/.cache/strata-inkling-manager")
    ;;
  twil)
    DEFAULT_SERVER_SCRIPT="$SCRIPT_DIR/run_twil_8b_optimized.sh"
    DEFAULT_STATE_DIR="$HOME/.cache/twil8-manager"
    OTHER_PROFILES=(qwen qwen4 qwen4-128 lfm inkling strata)
    OTHER_STATE_DIRS=("$HOME/.cache/qwen36-manager" "$HOME/.cache/qwen4-manager" "$HOME/.cache/qwen4-128-manager" "$HOME/.cache/lfm25-manager" "$HOME/.cache/inkling2-manager" "$HOME/.cache/strata-inkling-manager")
    ;;
  inkling)
    DEFAULT_SERVER_SCRIPT="$SCRIPT_DIR/run_inkling2_mini.sh"
    DEFAULT_STATE_DIR="$HOME/.cache/inkling2-manager"
    OTHER_PROFILES=(qwen qwen4 qwen4-128 lfm twil strata)
    OTHER_STATE_DIRS=("$HOME/.cache/qwen36-manager" "$HOME/.cache/qwen4-manager" "$HOME/.cache/qwen4-128-manager" "$HOME/.cache/lfm25-manager" "$HOME/.cache/twil8-manager" "$HOME/.cache/strata-inkling-manager")
    ;;
  strata)
    DEFAULT_SERVER_SCRIPT="$SCRIPT_DIR/run_strata_inkling.sh"
    DEFAULT_STATE_DIR="$HOME/.cache/strata-inkling-manager"
    OTHER_PROFILES=(qwen qwen4 qwen4-128 lfm twil inkling)
    OTHER_STATE_DIRS=("$HOME/.cache/qwen36-manager" "$HOME/.cache/qwen4-manager" "$HOME/.cache/qwen4-128-manager" "$HOME/.cache/lfm25-manager" "$HOME/.cache/twil8-manager" "$HOME/.cache/inkling2-manager")
    ;;
esac

SERVER_SCRIPT="${SERVER_SCRIPT:-$DEFAULT_SERVER_SCRIPT}"
PORT="${PORT:-8081}"
NGROK_DOMAIN_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/llamaserver/ngrok-domain"
NGROK_URL="${NGROK_URL:-}"
if [[ -z "$NGROK_URL" && -r "$NGROK_DOMAIN_FILE" ]]; then
  IFS= read -r NGROK_URL <"$NGROK_DOMAIN_FILE" || true
fi
STATE_DIR="${STATE_DIR:-$DEFAULT_STATE_DIR}"
API_KEY_FILE="${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}"
SERVER_TIMEOUT="${SERVER_TIMEOUT:-600}"
SERVER_NAME="llama-server"
[[ "$PROFILE" == "strata" ]] && SERVER_NAME="Strata supervisor"

SERVER_PID_FILE="$STATE_DIR/server.pid"
NGROK_PID_FILE="$STATE_DIR/ngrok.pid"
SERVER_LOG="$STATE_DIR/server.log"
NGROK_LOG="$STATE_DIR/ngrok.log"

usage() {
  cat <<USAGE
Usage: $(basename "$0") [qwen|qwen4|qwen4-128|lfm|twil|inkling|strata] {start|stop|status|restart|logs}

Profiles:
  qwen     Qwen3.6-35B-A3B using the proven llama.cpp b9333 build (default).
  qwen4    Qwen4-35B-A3B UD-Q4_K_M, expert cache, and 512K context.
  qwen4-128 Qwen4-35B-A3B UD-Q4_K_M, Q8 KV, larger expert cache, 128K context.
  lfm      LiquidAI LFM2.5-24B-A2B using its separate current llama.cpp build.
  twil     webAI TwIL-8B balanced Q4_K_M using llama.cpp b9850.
  inkling  Inkling 2 Mini IQ4_NL on a dedicated recent llama.cpp build.
  strata   Inkling 2 Mini SQ-15 through Strata's OpenAI-compatible server.

Examples:
  $(basename "$0") start          # backward-compatible: start Qwen
  $(basename "$0") qwen start
  $(basename "$0") qwen4 start
  $(basename "$0") qwen4-128 start
  $(basename "$0") lfm start
  $(basename "$0") twil start
  $(basename "$0") twil logs
  $(basename "$0") inkling start
  $(basename "$0") strata start

Commands:
  start    Start the selected inference-server profile and ngrok.
  stop     Stop processes started for the selected profile.
  status   Show status and log paths for the selected profile.
  restart  Stop, then start the selected profile.
  logs    Show recent server and ngrok output, plus Strata request activity.
  strata logs --follow    Follow live Strata request activity.

Environment:
  PORT=$PORT
  NGROK_URL (or set the hostname in $NGROK_DOMAIN_FILE)
  STATE_DIR=$STATE_DIR
  SERVER_SCRIPT=$SERVER_SCRIPT
  SERVER_TIMEOUT=$SERVER_TIMEOUT
  API_KEY_FILE=$API_KEY_FILE
USAGE
}

ensure_state_dir() {
  mkdir -p "$STATE_DIR"
}

read_pid() {
  local pid_file="$1"
  [[ -f "$pid_file" ]] || return 1
  local pid
  pid="$(<"$pid_file")"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  printf '%s\n' "$pid"
}

is_running() {
  local pid_file="$1"
  local pid
  pid="$(read_pid "$pid_file")" || return 1
  kill -0 "$pid" 2>/dev/null
}

check_other_profiles() {
  local i other_profile other_state_dir
  for i in "${!OTHER_PROFILES[@]}"; do
    other_profile="${OTHER_PROFILES[$i]}"
    other_state_dir="${OTHER_STATE_DIRS[$i]}"
    if is_running "$other_state_dir/server.pid" || is_running "$other_state_dir/ngrok.pid"; then
      printf 'Cannot start %s while the %s profile is running.\n' "$PROFILE" "$other_profile" >&2
      printf 'Stop it first with: %s %s stop\n' "$(basename "$0")" "$other_profile" >&2
      exit 1
    fi
  done
}

start_process() {
  local name="$1"
  local pid_file="$2"
  local log_file="$3"
  shift 3

  if is_running "$pid_file"; then
    printf '%s already running with PID %s\n' "$name" "$(read_pid "$pid_file")"
    return 0
  fi

  rm -f "$pid_file"
  printf 'Starting %s...\n' "$name"
  {
    printf '\n===== %s starting %s =====\n' "$(date -Is)" "$name"
    printf 'Command:'
    printf ' %q' "$@"
    printf '\n'
  } >>"$log_file"

  if command -v stdbuf >/dev/null 2>&1; then
    nohup stdbuf -oL -eL "$@" >>"$log_file" 2>&1 &
  else
    nohup "$@" >>"$log_file" 2>&1 &
  fi
  printf '%s\n' "$!" >"$pid_file"
  printf '%s started with PID %s\n' "$name" "$(<"$pid_file")"
}

stop_process() {
  local name="$1"
  local pid_file="$2"
  local pid

  if ! pid="$(read_pid "$pid_file")"; then
    printf '%s is not running (no PID file)\n' "$name"
    return 0
  fi

  if ! kill -0 "$pid" 2>/dev/null; then
    printf '%s is not running (stale PID %s)\n' "$name" "$pid"
    rm -f "$pid_file"
    return 0
  fi

  printf 'Stopping %s with PID %s...\n' "$name" "$pid"
  kill "$pid" 2>/dev/null || true

  for _ in {1..20}; do
    if ! kill -0 "$pid" 2>/dev/null; then
      rm -f "$pid_file"
      printf '%s stopped\n' "$name"
      return 0
    fi
    sleep 0.5
  done

  printf '%s did not stop cleanly; sending SIGKILL...\n' "$name"
  kill -9 "$pid" 2>/dev/null || true
  rm -f "$pid_file"
}

start() {
  ensure_state_dir
  check_other_profiles

  if [[ ! -x "$SERVER_SCRIPT" ]]; then
    printf 'Server script is missing or not executable: %s\n' "$SERVER_SCRIPT" >&2
    exit 1
  fi

  # Fail before starting ngrok if the large download is missing/incomplete.
  if [[ "$PROFILE" == "inkling" ]]; then
    local inkling_model="${MODEL_PATH:-$HOME/CEPH/LLM-models/Inkling-2-Mini/Inkling-2-Mini-IQ4_NL.gguf}"
    if [[ ! -r "$inkling_model" ]] || [[ $(stat -c %s "$inkling_model") -ne 17627940768 ]]; then
      printf 'Inkling IQ4_NL GGUF is missing or incomplete: %s (expected 17627940768 bytes)\n' "$inkling_model" >&2
      exit 1
    fi
  fi

  if ! command -v ngrok >/dev/null 2>&1; then
    printf 'ngrok was not found in PATH.\n' >&2
    exit 1
  fi

  : >"$SERVER_LOG"
  : >"$NGROK_LOG"

  start_process "$PROFILE $SERVER_NAME" "$SERVER_PID_FILE" "$SERVER_LOG" \
    env PORT="$PORT" SERVER_TIMEOUT="$SERVER_TIMEOUT" API_KEY_FILE="$API_KEY_FILE" "$SERVER_SCRIPT"
  start_process "$PROFILE ngrok" "$NGROK_PID_FILE" "$NGROK_LOG" \
    ngrok http "$PORT" --url="$NGROK_URL" --log=stdout --log-format=logfmt

  status
}

stop() {
  stop_process "$PROFILE ngrok" "$NGROK_PID_FILE"
  stop_process "$PROFILE $SERVER_NAME" "$SERVER_PID_FILE"
}

status_line() {
  local name="$1"
  local pid_file="$2"
  local pid

  if pid="$(read_pid "$pid_file")" && kill -0 "$pid" 2>/dev/null; then
    printf '%s: running (PID %s)\n' "$name" "$pid"
  else
    printf '%s: stopped\n' "$name"
  fi
}

status() {
  printf 'Profile: %s\n' "$PROFILE"
  if [[ -n "$NGROK_URL" ]]; then
    printf 'Domain: https://%s\n' "$NGROK_URL"
  else
    printf 'Domain: not configured\n'
  fi
  printf 'Port: %s\n' "$PORT"
  status_line "$SERVER_NAME" "$SERVER_PID_FILE"
  status_line "ngrok" "$NGROK_PID_FILE"
  printf 'Server script: %s\n' "$SERVER_SCRIPT"
  printf 'Server log: %s\n' "$SERVER_LOG"
  printf 'ngrok log: %s\n' "$NGROK_LOG"
}

strata_runtime_logs() (
  local api_key
  if ! api_key=$(head -n 1 -- "$API_KEY_FILE") || [[ -z "$api_key" ]]; then
    printf 'Cannot read Strata API key from %s\n' "$API_KEY_FILE" >&2
    return 1
  fi
  export LLAMASERVER_STRATA_API_KEY="$api_key"
  exec "${STRATA_BIN:-$HOME/.local/bin/strata}" logs \
    --url "http://127.0.0.1:$PORT" \
    --credential-env LLAMASERVER_STRATA_API_KEY --source runtime "$@"
)

logs() {
  if [[ $# -gt 0 ]]; then
    if [[ "$PROFILE" == strata && $# -eq 1 && "$1" == --follow ]]; then
      strata_runtime_logs --follow
      return
    fi
    printf 'Usage: %s strata logs [--follow]\n' "$(basename "$0")" >&2
    return 2
  fi
  printf 'Profile: %s\n' "$PROFILE"
  if [[ "$PROFILE" == strata ]]; then
    printf 'Strata request activity:\n'
    strata_runtime_logs || printf 'Live request activity unavailable.\n' >&2
    printf '\n'
  fi
  printf 'Server log: %s\n' "$SERVER_LOG"
  [[ -f "$SERVER_LOG" ]] && tail -n 80 "$SERVER_LOG" || true
  printf '\nngrok log: %s\n' "$NGROK_LOG"
  [[ -f "$NGROK_LOG" ]] && tail -n 80 "$NGROK_LOG" || true
}

case "$COMMAND" in
  start|restart)
    if [[ -z "$NGROK_URL" ]]; then
      printf 'Set NGROK_URL or put the tunnel hostname in %s.\n' "$NGROK_DOMAIN_FILE" >&2
      exit 1
    fi
    if [[ "$COMMAND" == restart ]]; then
      stop
    fi
    start
    ;;
  stop)
    stop
    ;;
  status)
    status
    ;;
  logs)
    logs "${@:2}"
    ;;
  -h|--help|help|"")
    usage
    ;;
  *)
    printf 'Unknown command: %s\n\n' "$COMMAND" >&2
    usage >&2
    exit 2
    ;;
esac
