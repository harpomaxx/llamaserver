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
- llama-server request timeout: `600` seconds (`SERVER_TIMEOUT`)
- API key file: `~/.cache/qwen36-manager/llama-api-keys.txt` (`API_KEY_FILE`)

Create the default key file with one bearer token per line:

```bash
mkdir -p ~/.cache/qwen36-manager
printf '%s\n' 'your-secret-token' > ~/.cache/qwen36-manager/llama-api-keys.txt
chmod 600 ~/.cache/qwen36-manager/llama-api-keys.txt
```

Clients must send the configured token as:

```http
Authorization: Bearer your-secret-token
```

You can override the port, ngrok URL, state directory, llama-server timeout, or API key file:

```bash
PORT=8081 NGROK_URL=convergent-muhly-maryrose.ngrok-free.dev SERVER_TIMEOUT=900 API_KEY_FILE=~/.cache/qwen36-manager/llama-api-keys.txt ./llamaserver.sh start
```

## Requirements

- `ngrok` must be installed and configured.
- `llama-server` must exist at the path configured in
  `run_qwen36_35b_a3b_llama_optimized.sh`.
