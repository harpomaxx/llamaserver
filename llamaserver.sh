#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SERVER_SCRIPT="${SERVER_SCRIPT:-$SCRIPT_DIR/run_qwen36_35b_a3b_llama_optimized.sh}"

PORT="${PORT:-8081}"
NGROK_URL="${NGROK_URL:-convergent-muhly-maryrose.ngrok-free.dev}"
STATE_DIR="${STATE_DIR:-$HOME/.cache/qwen36-manager}"

SERVER_PID_FILE="$STATE_DIR/server.pid"
NGROK_PID_FILE="$STATE_DIR/ngrok.pid"
SERVER_LOG="$STATE_DIR/server.log"
NGROK_LOG="$STATE_DIR/ngrok.log"

usage() {
  cat <<USAGE
Usage: $(basename "$0") {start|stop|status|restart|logs}

Commands:
  start    Start llama-server and ngrok.
  stop     Stop llama-server and ngrok started by this script.
  status   Show whether llama-server and ngrok are running.
  restart  Stop, then start both processes.
  logs     Show log file locations and tail recent output.

Environment:
  PORT=$PORT
  NGROK_URL=$NGROK_URL
  STATE_DIR=$STATE_DIR
  SERVER_SCRIPT=$SERVER_SCRIPT
  SERVER_TIMEOUT=${SERVER_TIMEOUT:-600}  # llama-server --timeout seconds
  API_KEY_FILE=${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}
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
  nohup "$@" >>"$log_file" 2>&1 &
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

  if [[ ! -x "$SERVER_SCRIPT" ]]; then
    printf 'Server script is missing or not executable: %s\n' "$SERVER_SCRIPT" >&2
    exit 1
  fi

  if ! command -v ngrok >/dev/null 2>&1; then
    printf 'ngrok was not found in PATH.\n' >&2
    exit 1
  fi

  : >"$SERVER_LOG"
  : >"$NGROK_LOG"

  start_process "llama-server" "$SERVER_PID_FILE" "$SERVER_LOG" env PORT="$PORT" SERVER_TIMEOUT="${SERVER_TIMEOUT:-600}" API_KEY_FILE="${API_KEY_FILE:-$HOME/.cache/qwen36-manager/llama-api-keys.txt}" "$SERVER_SCRIPT"
  start_process "ngrok" "$NGROK_PID_FILE" "$NGROK_LOG" ngrok http "$PORT" --url="$NGROK_URL"

  status
}

stop() {
  stop_process "ngrok" "$NGROK_PID_FILE"
  stop_process "llama-server" "$SERVER_PID_FILE"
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
  printf 'Domain: https://%s\n' "$NGROK_URL"
  printf 'Port: %s\n' "$PORT"
  status_line "llama-server" "$SERVER_PID_FILE"
  status_line "ngrok" "$NGROK_PID_FILE"
  printf 'Server log: %s\n' "$SERVER_LOG"
  printf 'ngrok log: %s\n' "$NGROK_LOG"
}

logs() {
  printf 'Server log: %s\n' "$SERVER_LOG"
  [[ -f "$SERVER_LOG" ]] && tail -n 40 "$SERVER_LOG" || true
  printf '\nngrok log: %s\n' "$NGROK_LOG"
  [[ -f "$NGROK_LOG" ]] && tail -n 40 "$NGROK_LOG" || true
}

case "${1:-}" in
  start)
    start
    ;;
  stop)
    stop
    ;;
  status)
    status
    ;;
  restart)
    stop
    start
    ;;
  logs)
    logs
    ;;
  -h|--help|help|"")
    usage
    ;;
  *)
    printf 'Unknown command: %s\n\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac
