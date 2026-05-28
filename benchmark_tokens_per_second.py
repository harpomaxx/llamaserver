#!/usr/bin/env python3
"""Benchmark output tokens/second for an OpenAI-compatible chat endpoint.

Works with llama.cpp's `llama-server` `/v1/chat/completions` endpoint and most
OpenAI-compatible servers.

Examples:
  python3 benchmark_tokens_per_second.py --base-url http://127.0.0.1:8081/v1
  python3 benchmark_tokens_per_second.py --base-url https://example.ngrok-free.dev/v1 --api-key "$TOKEN"
  LLAMA_API_KEY=secret python3 benchmark_tokens_per_second.py --runs 5 --max-tokens 512
"""

from __future__ import annotations

import argparse
import json
import os
import statistics
import sys
import time
import urllib.error
import urllib.request
from typing import Any


DEFAULT_PROMPT = (
    "Write a detailed, self-contained explanation of how transformer language "
    "models perform autoregressive text generation. Keep writing until you reach "
    "the response limit."
)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Measure completion tokens/second for an OpenAI-compatible chat model."
    )
    parser.add_argument(
        "--base-url",
        default=os.environ.get("OPENAI_BASE_URL", "http://127.0.0.1:8081/v1"),
        help="OpenAI-compatible base URL, e.g. http://127.0.0.1:8081/v1",
    )
    parser.add_argument(
        "--model",
        default=os.environ.get("MODEL", "local-model"),
        help="Model name to send in the request. llama.cpp often accepts any value.",
    )
    parser.add_argument(
        "--api-key",
        default=os.environ.get("LLAMA_API_KEY") or os.environ.get("OPENAI_API_KEY"),
        help="Bearer token. Defaults to LLAMA_API_KEY or OPENAI_API_KEY if set.",
    )
    parser.add_argument("--prompt", default=DEFAULT_PROMPT, help="Prompt to benchmark with.")
    parser.add_argument("--system", default="You are a helpful assistant.", help="System prompt.")
    parser.add_argument("--max-tokens", type=int, default=256, help="Maximum generated tokens per run.")
    parser.add_argument("--temperature", type=float, default=0.0, help="Sampling temperature.")
    parser.add_argument("--runs", type=int, default=3, help="Measured runs.")
    parser.add_argument("--warmup", type=int, default=1, help="Warmup runs not included in results.")
    parser.add_argument("--timeout", type=float, default=600, help="HTTP timeout in seconds.")
    parser.add_argument(
        "--print-output",
        action="store_true",
        help="Print each generated response after measuring it.",
    )
    return parser.parse_args()


def chat_completion(args: argparse.Namespace) -> dict[str, Any]:
    base_url = args.base_url.rstrip("/")
    url = f"{base_url}/chat/completions"
    payload = {
        "model": args.model,
        "messages": [
            {"role": "system", "content": args.system},
            {"role": "user", "content": args.prompt},
        ],
        "max_tokens": args.max_tokens,
        "temperature": args.temperature,
        "stream": False,
    }

    headers = {"Content-Type": "application/json"}
    if args.api_key:
        headers["Authorization"] = f"Bearer {args.api_key}"

    request = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers=headers,
        method="POST",
    )

    start = time.perf_counter()
    try:
        with urllib.request.urlopen(request, timeout=args.timeout) as response:
            body = response.read().decode("utf-8")
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {exc.code} from {url}: {detail}") from exc
    except urllib.error.URLError as exc:
        raise RuntimeError(f"Could not connect to {url}: {exc}") from exc
    elapsed = time.perf_counter() - start

    data = json.loads(body)
    data["_elapsed_seconds"] = elapsed
    return data


def approximate_tokens(text: str) -> int:
    """Fallback when the server does not return usage.completion_tokens."""
    # A rough English/code approximation. Server-reported usage is preferred.
    return max(1, int(len(text) / 4))


def extract_result(data: dict[str, Any]) -> tuple[str, int, float]:
    elapsed = float(data["_elapsed_seconds"])
    text = ""
    try:
        text = data["choices"][0]["message"].get("content") or ""
    except (KeyError, IndexError, TypeError):
        pass

    usage = data.get("usage") or {}
    completion_tokens = usage.get("completion_tokens")
    if completion_tokens is None:
        completion_tokens = usage.get("completionTokens")
    if completion_tokens is None:
        completion_tokens = approximate_tokens(text)
        print(
            "warning: response did not include usage.completion_tokens; "
            f"using rough estimate ({completion_tokens} tokens)",
            file=sys.stderr,
        )

    return text, int(completion_tokens), elapsed


def summarize(tokens_per_second: list[float]) -> None:
    if not tokens_per_second:
        return
    print("\nSummary")
    print("-------")
    print(f"runs:     {len(tokens_per_second)}")
    print(f"mean:     {statistics.mean(tokens_per_second):.2f} tok/s")
    print(f"median:   {statistics.median(tokens_per_second):.2f} tok/s")
    print(f"min:      {min(tokens_per_second):.2f} tok/s")
    print(f"max:      {max(tokens_per_second):.2f} tok/s")
    if len(tokens_per_second) > 1:
        print(f"stdev:    {statistics.stdev(tokens_per_second):.2f} tok/s")


def main() -> int:
    args = parse_args()
    total = args.warmup + args.runs
    measured_tps: list[float] = []

    print(f"Endpoint: {args.base_url.rstrip('/')}/chat/completions")
    print(f"Model:    {args.model}")
    print(f"Runs:     {args.runs} measured + {args.warmup} warmup")
    print(f"Limit:    {args.max_tokens} max completion tokens\n")

    for i in range(total):
        label = "warmup" if i < args.warmup else f"run {i - args.warmup + 1}"
        data = chat_completion(args)
        text, tokens, elapsed = extract_result(data)
        tps = tokens / elapsed if elapsed > 0 else 0.0

        if i >= args.warmup:
            measured_tps.append(tps)

        print(f"{label:>8}: {tokens:5d} tokens in {elapsed:8.3f}s = {tps:8.2f} tok/s")
        if args.print_output:
            print("\n--- output ---")
            print(text)
            print("--- end output ---\n")

    summarize(measured_tps)
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        raise SystemExit(130)
    except Exception as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(1)
