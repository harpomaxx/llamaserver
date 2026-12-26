# Qwen3.6, Qwen4, LFM, TwIL, Inkling llama.cpp, and Strata server

Profile-aware wrapper scripts for running Qwen3.6-35B-A3B, Qwen4-35B-A3B,
LiquidAI LFM2.5-24B-A2B, webAI TwIL-8B, or Inkling 2 Mini behind the same authenticated
llama.cpp and ngrok endpoint.

## Profiles

- `qwen` (default): preserves the existing Qwen3.6 launcher and its proven
  llama.cpp b9333 CUDA build.
- `qwen4`: uses Qwen4-35B-A3B UD-Q4_K_M with a dedicated current llama.cpp
  CUDA build, a GPU MoE expert cache, lazy local Engram access, and a
  quality-oriented 512K context.
- `qwen4-128`: daily coding profile for the same Q4_K_M weights, with 128K
  Q8 KV, a larger GPU expert cache, and a larger prompt micro-batch.
- `lfm`: uses the official LFM2.5-24B-A2B QAD Q4_0 GGUF and a separate,
  current llama.cpp CUDA build.
- `twil`: uses the official balanced TwIL-8B Q4_K_M GGUF and a dedicated
  llama.cpp b9850 CUDA build.
- `inkling`: uses ggml-org's upstream-compatible Inkling 2 Mini IQ4_NL GGUF
  (17.6 GB) and a separate recent CUDA build for the TITAN V (sm_70).
- `strata`: uses Strata's OpenAI-compatible Inkling server with the higher-quality
  SQ-15 model, hybrid GPU/RAM placement, and its dedicated Volta CUDA 12 engine.

Only one managed profile can run at a time because all profiles default to port
8081 and the same ngrok domain.

## Usage

The old commands remain backward compatible and select Qwen:

```bash
./llamaserver.sh start
./llamaserver.sh status
./llamaserver.sh logs
./llamaserver.sh restart
./llamaserver.sh stop
```

Select a profile explicitly:

```bash
./llamaserver.sh qwen start
./llamaserver.sh qwen status
./llamaserver.sh qwen4 start
./llamaserver.sh qwen4 status
./llamaserver.sh qwen4 logs
./llamaserver.sh qwen4 stop
./llamaserver.sh qwen4-128 start
./llamaserver.sh qwen4-128 status
./llamaserver.sh qwen4-128 logs
./llamaserver.sh qwen4-128 stop
./llamaserver.sh lfm start
./llamaserver.sh lfm status
./llamaserver.sh lfm logs
./llamaserver.sh lfm stop
./llamaserver.sh twil start
./llamaserver.sh twil status
./llamaserver.sh twil logs
./llamaserver.sh twil stop
./llamaserver.sh inkling start
./llamaserver.sh inkling status
./llamaserver.sh inkling logs
./llamaserver.sh inkling stop
./llamaserver.sh strata start
./llamaserver.sh strata status
./llamaserver.sh strata logs           # recent requests, startup, and ngrok logs
./llamaserver.sh strata logs --follow  # live request activity; Ctrl+C exits
./llamaserver.sh strata stop
```

On this host, `~/llamaserver.sh` is a local convenience wrapper that forwards
arguments to `~/llamaserver/llamaserver.sh`. It lives outside the repository
and does not need to change when the repository is updated.

## Model launchers

### Qwen

- Script: `run_qwen36_35b_a3b_llama_optimized.sh`
- Model: `unsloth/Qwen3.6-35B-A3B-GGUF`
- llama.cpp: `~/.unsloth/llama.cpp/build-cuda/bin/llama-server`
- State: `~/.cache/qwen36-manager`

The Qwen launcher and known-good llama.cpp checkout were not modified. A
verified rollback copy of the complete checkout and CUDA build is stored at:

```text
~/CEPH/backups/llama.cpp-qwen-working-b9333-35c9b1f39
```

### Qwen4

- Script: `run_qwen4_35b_a3b_optimized.sh`
- Model alias: `Qwen4-35B-A3B`
- Quant: Unsloth `UD-Q4_K_M`, selected for coding quality rather than minimum
  memory use
- Model shards: `~/.local/share/qwen4/` (35.2 GB total)
- Dedicated build: `~/.local/opt/llama.cpp-qwen4/build-cuda/bin/llama-server`
- Build source: upstream llama.cpp commit `0c93da0`, CUDA architecture 70
- State: `~/.cache/qwen4-manager`
- Default context: 524288 tokens
- KV cache: Q4_0 for both K and V; this permits twice the context while the
  model weights remain quality-oriented UD-Q4_K_M
- MoE placement: all routed experts backed by CPU RAM, with a 2048 MiB GPU
  expert cache and 90% CPU-share policy after the cache fills
- Engram/PLE: local SSD, mmap plus lazy row loading, explicitly kept off GPU
- Speculation: disabled by default for stability. The current qwen4exp MTP
  replay path has produced long-generation crashes; use `ENABLE_MTP=1` only
  for controlled short benchmarks.
- Reasoning effort: `high`; reasoning traces are not retained in history

The tested 512K default prioritizes a very large coding context while retaining
the Q4 model. It uses about 11.2 GiB of the TITAN V's 12 GiB and produced about
37 generated tokens/s in the initial short-prompt benchmark. The model supports
1M natively, but a full 1M allocation would require disabling or sharply
reducing the GPU expert cache and would reduce throughput. Useful one-start
overrides include:

```bash
CTX_SIZE=262144 CACHE_TYPE_K=q8_0 CACHE_TYPE_V=q8_0 ~/llamaserver.sh qwen4 start
CTX_SIZE=131072 CACHE_TYPE_K=q8_0 CACHE_TYPE_V=q8_0 ~/llamaserver.sh qwen4 start
ENABLE_MTP=1 SPEC_DRAFT_N_MAX=1 ~/llamaserver.sh qwen4 start
MOE_CACHE_MIB=2560 ~/llamaserver.sh qwen4 start
```

The Qwen4 build is independent of the proven Qwen3.6 build, so either profile
can be restored without modifying the other.

### Qwen4 fast 128K

- Manager profile: `qwen4-128`
- Script: `run_qwen4_35b_a3b_128k.sh`
- Model alias: `Qwen4-35B-A3B-128K`
- Context: 131072 tokens
- KV cache: Q8_0 for both K and V, prioritizing long-context fidelity
- GPU MoE expert cache: 5120 MiB by default
- Prompt batching: batch 2048, micro-batch 512
- MTP: disabled for stability
- Reasoning effort: high

This profile uses the same verified UD-Q4_K_M weights as `qwen4`; it does not
make another model copy. The smaller context frees VRAM for a larger expert
cache and micro-batch. That can improve prompt and generation throughput, but
an uncached N-token prompt still requires evaluating N tokens. If the 5120 MiB
cache or the 512-token micro-batch proves too aggressive, start once with
`MOE_CACHE_MIB=4096` and/or `UBATCH_SIZE=256`.

### LFM

- Script: `run_lfm25_24b_a2b_optimized.sh`
- Model alias: `LFM2.5-24B-A2B`
- Default GGUF:
  `~/CEPH/LLM-models/LFM2.5-24B-A2B/LFM2.5-24B-A2B-QAD-Q4_0.gguf`
- Separate llama.cpp build:
  `~/.local/opt/llama.cpp-lfm/build-cuda/bin/llama-server`
- State: `~/.cache/lfm25-manager`
- Default context: 131072 tokens (the model's full trained context)
- Default MoE split: `N_CPU_MOE=16`, with the remaining expert layers and
  non-expert tensors offloaded to CUDA
- Default GPU layer target: `GPU_LAYERS=99`

These defaults were measured on the 12 GB NVIDIA TITAN V at approximately
59 generated tokens/second while using about 10.5 GB of VRAM. They provide
substantially better throughput than keeping all 40 MoE expert blocks on the
CPU, which produced only about 30–32 tokens/second.

The 131K context consumes approximately 1.36 GB of VRAM for the Q8 KV cache.
`N_CPU_MOE=16` therefore leaves useful headroom for normal operation. A more
aggressive value such as `N_CPU_MOE=14` reached approximately 63 tokens/second
but reduced the available VRAM margin. Values of 12 or lower are not
recommended with the full context on a 12 GB GPU.

For a smaller context and higher throughput, a tested 32K configuration is:

```bash
CTX_SIZE=32768 N_CPU_MOE=10 GPU_LAYERS=99 ./llamaserver.sh lfm start
```

That configuration reached approximately 76 generated tokens/second while
using about 11.2 GB of VRAM. Environment overrides apply to one invocation and
do not modify the launcher defaults.

Set `PRESERVE_THINKING=true` to retain earlier reasoning in the LFM chat
template. Its default is `false`.

### TwIL

- Script: `run_twil_8b_optimized.sh`
- Model alias: `TwIL-8B`
- Default GGUF:
  `~/CEPH/LLM-models/TwIL-8B/TwIL-8B-Q4_K_M-balanced.gguf`
- Dedicated llama.cpp build:
  `~/.local/opt/llama.cpp-twil/build-cuda/bin/llama-server`
- State: `~/.cache/twil8-manager`
- Default context: 65536 tokens
- GPU layers: all (`GPU_LAYERS=99`)
- Sampling: temperature 1.0 and top-p 0.95, matching the model's shipped
  generation configuration

The official model card recommends allowing up to 32768 generated tokens for
high-effort reasoning. Set this as `max_tokens` in the client request. With the
65536-token server context, that leaves roughly 32768 tokens for the prompt.
TwIL opens a reasoning block by default; set `ENABLE_THINKING=false` for lower
latency at reduced reasoning quality.

### Inkling 2 Mini (IQ4_NL, experimental)

- Script: `run_inkling2_mini.sh`
- Model: [ggml-org/Inkling-2-Mini-GGUF](https://huggingface.co/ggml-org/Inkling-2-Mini-GGUF), `Inkling-2-Mini-IQ4_NL.gguf` (17,627,940,768 bytes, 16.42 GiB). Its MoE experts in layers 0–19 are imatrix-calibrated IQ4_NL; other weights remain Q8_0.
- Build: `~/.local/opt/llama.cpp-inkling/build-cuda-latest/bin/llama-server`, built from upstream commit `0e4e925` (llama.cpp 1.1.0-dev) with `CMAKE_CUDA_ARCHITECTURES=70`. The previous working Inkling binary remains under `build-cuda/` at commit `77026f6` for rollback. The Qwen/LFM/TwIL builds were not modified.
- State: `~/.cache/inkling2-manager`
- Speed-oriented tested defaults: 65536 context, Q4_0 KV cache, 12 initial MoE layers' experts in CPU RAM, other eligible layers on GPU. `--fit off --no-op-offload` avoids an upstream looped-model CUDA compute-buffer problem ([llama.cpp issue #32910](https://github.com/ggml-org/llama.cpp/issues/32910)); the automatic fit cannot work with CPU MoE overrides on this build. Set `N_CPU_MOE`, `CTX_SIZE`, or `GPU_LAYERS` to experiment. `--no-mmproj` means text-only (no image input).
- The quantized weights still *do not fit entirely in the TITAN V*. This profile requires GPU **and** system-RAM offloading. On the TITAN V at 64K, Q4_0 KV plus a 12-layer CPU split produced about 19.1 generated tokens/s in a 256-token benchmark after updating llama.cpp to commit `0e4e925`, using about 11.2 GiB VRAM with 0.84 GiB free. The previous build produced about 16.9 tokens/s, so the update improved this test by roughly 13%. The safer 14-layer split produced about 15.1 tokens/s and left 1.95 GiB free. These validate allocation and short inference, not processing of a genuinely 64K-token prompt or long-context answer quality. Override with `N_CPU_MOE=14` if the faster default proves unstable.

Download the full file onto Ceph (not the nearly-full local root filesystem). `download_inkling2_mini.sh` resumes a partial download, checks its published SHA-256, and atomically renames it to the runnable filename on success:

```bash
~/llamaserver/download_inkling2_mini.sh
```

The download finished and passed SHA-256 verification. Its log is `~/CEPH/LLM-models/Inkling-2-Mini/download-IQ4_NL.log`. A `.part` file is deliberately not accepted as a runnable model.

The original Qwen server was stopped and Inkling started for the smoke test. To switch from Qwen to Inkling again later:

```bash
~/llamaserver.sh qwen stop
~/llamaserver.sh inkling start
~/llamaserver.sh inkling logs
```

Check that logs show a ready server and send a small test request before treating it as working. If CUDA runs out of memory, increase `N_CPU_MOE` (up to 24) and/or use `CTX_SIZE=4096`; if system RAM becomes tight, use a smaller quantization (update the expected size checks in both launcher and manager when changing models). Do not run Qwen and Inkling together. To roll back: `~/llamaserver.sh inkling stop; ~/llamaserver.sh qwen start`.

Sources: [official model card](https://huggingface.co/thinkingmachines/Inkling-2-Mini), [ggml-org GGUF card and quality measurements](https://huggingface.co/ggml-org/Inkling-2-Mini-GGUF).

### Strata Inkling 2 Mini

- Manager profile: `strata`
- Supervisor: `run_strata_inkling.sh`
- Strata Terminal: `~/.local/bin/strata` 0.2.22 / terminal build 0.1.69
- Engine: `strata-inkling` 0.1.69, CUDA 12 Volta package
- Model: `Inkling-2-Mini-SQ-15.strata` (14.35 GB), stored under `~/CEPH/LLM-models/Strata/`
- OpenAI model ID: `inkling-2-mini-sq-15`
- Context: 131072 tokens
- KV format: `k8v4`
- Vision: disabled
- API: OpenAI-compatible in Strata LAN mode on port `8081` (local URL `http://127.0.0.1:8081/v1`, LAN URL uses the host's current address), using the same bearer key file as the llama.cpp profiles
- Public endpoint: the shared ngrok URL; clients continue to append `/v1`

The supervisor starts Strata non-interactively, then remains alive so the generic manager can track and stop Strata reliably. The API key is passed by environment-variable name rather than placed in the command line. Only one of the llama.cpp or Strata profiles may run at once.

SQ-15 was selected over SQ-10 because answer quality is the priority. It runs hybrid on the 12 GB TITAN V. At 128K, the tested placement kept about 6.79 GiB of experts on the GPU and 4.65 GiB of expert allocation in RAM; Strata mapped about 847 MiB of the KV cache into host RAM. Loading the engine itself takes roughly 2.5 minutes, with additional setup/probing time on a newly changed configuration. The ready server used about 11.2 GiB VRAM with roughly 0.9 GiB free.

At 64K, a 256-token authenticated OpenAI API benchmark measured **31.2 generated tokens/s** and 49.3 prompt tokens/s. Strata's 128K startup probe reported about 29 plain decoding tokens/s; a genuine long-prompt benchmark has not yet been run. The comparable latest llama.cpp test measured about 19.1 generated tokens/s. Strata tested its built-in DSpark drafter automatically but left it off because the mixed probe reached only 1.08x overall (code 1.22x, chat 0.97x), below its 1.10x threshold. Override with `STRATA_DRAFTING=dspark` for code-heavy experiments.

Useful overrides for one start:

```bash
STRATA_MODEL=SQ-10 ~/llamaserver.sh strata start
STRATA_DRAFTING=dspark ~/llamaserver.sh strata start
STRATA_TUNE=quick ~/llamaserver.sh strata start
```

Strata daemonizes its engine; do not start it directly on port 8081 while a managed profile is active. Use the manager commands so ngrok and cleanup remain synchronized.

## Shared defaults

- Port: `8081`
- Tunnel hostname: set `NGROK_URL` or put the hostname (without `https://`)
  on the first line of `${XDG_CONFIG_HOME:-$HOME/.config}/llamaserver/ngrok-domain`.
  Keep the actual hostname outside the repository.
- Request timeout: `600` seconds (`SERVER_TIMEOUT`)
- API key file: `~/.cache/qwen36-manager/llama-api-keys.txt`
- Qwen3.6 logs: `~/.cache/qwen36-manager/`
- Qwen4 logs: `~/.cache/qwen4-manager/`
- LFM logs: `~/.cache/lfm25-manager/`
- TwIL logs: `~/.cache/twil8-manager/`
- Inkling llama.cpp logs: `~/.cache/inkling2-manager/`
- Strata manager logs: `~/.cache/strata-inkling-manager/`
- Strata engine log: `~/.local/state/strata/launch/inkling-strata-128k.engine.log`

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

## Benchmark tokens per second

Use `benchmark_tokens_per_second.py` with either profile's local endpoint:

```bash
LLAMA_API_KEY="$TOKEN" \
python3 benchmark_tokens_per_second.py \
  --base-url http://127.0.0.1:8081/v1 \
  --model LFM2.5-24B-A2B \
  --runs 5 \
  --max-tokens 512
```

The script reports per-run tokens/sec and summary statistics. If the server
does not return `usage.completion_tokens`, it falls back to a rough text-length
token estimate.

## Requirements

- `ngrok` installed and configured.
- The selected profile's llama-server executable and model available.
- The Ceph mount available before starting LFM, TwIL, Inkling, or Strata.
- Strata Terminal installed at `~/.local/bin/strata` for the `strata` profile.
- Python 3 for `benchmark_tokens_per_second.py`.
