# Benchmark Results

Date: 2026-05-28

## Hardware tested

- GPU: NVIDIA TITAN V
- VRAM: 12,288 MiB
- Driver: 580.159.03
- PCI bus ID: 00000000:08:00.0

## Model and server configuration

- Model alias: `Qwen3.6-35B-A3B`
- Server: `llama-server`
- Endpoint tested: local OpenAI-compatible `/v1/chat/completions`
- Server launch script: [`run_qwen36_35b_a3b_llama_optimized.sh`](https://github.com/harpomaxx/llamaserver/blob/a3224ee18e69ddc6619a8df3e373d2a618eaf12b/run_qwen36_35b_a3b_llama_optimized.sh)
- Repository commit: `a3224ee18e69ddc6619a8df3e373d2a618eaf12b`

## Benchmark command

```bash
LLAMA_API_KEY=<redacted> \
python3 benchmark_tokens_per_second.py \
  --base-url http://127.0.0.1:8081/v1 \
  --model Qwen3.6-35B-A3B \
  --runs 5 \
  --warmup 1 \
  --max-tokens 512
```

## Results

| Run | Completion tokens | Time (s) | Tokens/sec |
| --- | ---: | ---: | ---: |
| Warmup | 512 | 14.424 | 35.50 |
| 1 | 512 | 14.303 | 35.80 |
| 2 | 512 | 14.279 | 35.86 |
| 3 | 512 | 14.340 | 35.70 |
| 4 | 512 | 14.385 | 35.59 |
| 5 | 512 | 14.378 | 35.61 |

Summary for measured runs only:

- Runs: 5
- Mean: 35.71 tokens/sec
- Median: 35.70 tokens/sec
- Min: 35.59 tokens/sec
- Max: 35.86 tokens/sec
- Standard deviation: 0.11 tokens/sec
