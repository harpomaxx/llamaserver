# Qwen Llama Server

Small wrapper scripts for running the Qwen3.6 35B A3B llama.cpp server and
publishing it through a fixed ngrok domain.

## Usage

Start the server and ngrok:

```bash
./llamaserver.sh start
```

Check status:

```bash
./llamaserver.sh status
```

Stop both processes:

```bash
./llamaserver.sh stop
```

Restart both processes:

```bash
./llamaserver.sh restart
```

Show recent logs:

```bash
./llamaserver.sh logs
```

## Defaults

- Server script: `run_qwen36_35b_a3b_llama_optimized.sh`
- Port: `8081`
- Public URL: `https://convergent-muhly-maryrose.ngrok-free.dev`
- State directory: `~/.cache/qwen36-manager`
- Server log: `~/.cache/qwen36-manager/server.log`
- ngrok log: `~/.cache/qwen36-manager/ngrok.log`

You can override the port, ngrok URL, or state directory:

```bash
PORT=8081 NGROK_URL=convergent-muhly-maryrose.ngrok-free.dev ./llamaserver.sh start
```

## Requirements

- `ngrok` must be installed and configured.
- `llama-server` must exist at the path configured in
  `run_qwen36_35b_a3b_llama_optimized.sh`.
