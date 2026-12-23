#!/usr/bin/env python3
"""Noise-controlled benchmark harness for Kagerou / Splash-M1 (Fable-5)."""

from __future__ import annotations

import argparse
import json
import re
import statistics
import subprocess
import time
import urllib.error
import urllib.request
import uuid
from datetime import datetime, timezone
from pathlib import Path

DEFAULT_URL = "http://127.0.0.1:8088"
LEDGER_PATH = Path(__file__).parent / "ledger.jsonl"

CASES = [
    {
        "name": "sequence",
        "max_tokens": 192,
        "prompt": "Output only the integers from 1 to 120 separated by a single space. Do not add any explanation.",
        "check": "sequence",
    },
    {
        "name": "code",
        "max_tokens": 384,
        "prompt": (
            "Write a clean Python function `merge_intervals(intervals: list[tuple[int, int]]) -> list[tuple[int, int]]` "
            "that merges overlapping or adjacent closed intervals and returns them sorted. Output only Python code."
        ),
        "check": "code_intervals",
    },
    {
        "name": "json",
        "max_tokens": 256,
        "prompt": (
            "Return ONLY a valid JSON object (no markdown fences, no commentary) representing a catalog of 5 Apple Silicon "
            "chips (M1, M1 Pro, M1 Max, M2, M3) with keys: name, cores_gpu, memory_bandwidth_gbps, max_ram_gb."
        ),
        "check": "json_parse",
    },
    {
        "name": "prose",
        "max_tokens": 256,
        "prompt": (
            "Write a vivid, atmospheric paragraph describing a lone black wolf standing on a basalt ridge beneath a crimson "
            "moon as mountain mist rolls through pine valleys."
        ),
        "check": "nonempty",
    },
]


def get_power_state() -> str:
    try:
        out = subprocess.check_output(["pmset", "-g", "batt"], text=True, timeout=5)
        first = out.splitlines()[0].strip() if out else "unknown"
        return first
    except Exception as exc:
        return f"error:{exc}"


def fetch_metrics(base_url: str) -> dict[str, float | str]:
    url = f"{base_url}/metrics"
    try:
        with urllib.request.urlopen(url, timeout=10) as resp:
            text = resp.read().decode("utf-8", errors="replace")
    except Exception as exc:
        return {"error": str(exc)}
    data: dict[str, float | str] = {}
    for line in text.splitlines():
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) != 2:
            continue
        key, val = parts
        try:
            fval = float(val)
        except ValueError:
            continue
        data[key] = fval
    return data


def active_label(metrics: dict[str, float | str], prefix: str) -> str:
    for k, v in metrics.items():
        if k.startswith(prefix) and v == 1.0:
            m = re.search(r'state="([^"]+)"', k)
            if m:
                return m.group(1)
    return "unknown"


def check_output(kind: str, text: str) -> bool:
    if kind == "nonempty":
        return len(text.strip()) > 40
    if kind == "sequence":
        nums = re.findall(r"\d+", text)
        return len(nums) >= 40 and nums[:5] == ["1", "2", "3", "4", "5"]
    if kind == "json_parse":
        cleaned = text.strip()
        if cleaned.startswith("```"):
            cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
            cleaned = re.sub(r"\s*```$", "", cleaned)
        try:
            obj = json.loads(cleaned)
            return isinstance(obj, (dict, list)) and len(obj) > 0
        except Exception:
            return False
    if kind == "code_intervals":
        code = text.strip()
        if "```" in code:
            m = re.search(r"```(?:python)?\s*(.*?)```", code, re.S)
            if m:
                code = m.group(1)
        ns: dict = {}
        try:
            exec("from __future__ import annotations\n" + code, ns)
            fn = ns.get("merge_intervals")
            if not callable(fn):
                return False
            assert fn([]) == []
            assert fn([(1, 3), (2, 6), (8, 10)]) == [(1, 6), (8, 10)]
            assert fn([(1, 2), (3, 4)]) == [(1, 4)]
            assert fn([(5, 7), (1, 3), (2, 6)]) == [(1, 7)]
            return True
        except Exception:
            return False
    return True


def run_chat_stream(
    base_url: str,
    model: str,
    prompt: str,
    max_tokens: int,
    cache_salt: str | None = None,
) -> dict:
    payload: dict = {
        "model": model,
        "messages": [{"role": "user", "content": prompt}],
        "max_tokens": max_tokens,
        "temperature": 0.0,
        "stream": True,
        "stream_options": {"include_usage": True},
    }
    if cache_salt:
        payload["cache_salt"] = cache_salt
    body = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        f"{base_url}/v1/chat/completions",
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    t0 = time.perf_counter()
    t_first: float | None = None
    chunks: list[str] = []
    usage: dict = {}
    with urllib.request.urlopen(req, timeout=180) as resp:
        for raw_line in resp:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line.startswith("data:"):
                continue
            data_str = line[5:].strip()
            if data_str == "[DONE]":
                break
            try:
                evt = json.loads(data_str)
            except json.JSONDecodeError:
                continue
            if evt.get("usage"):
                usage = evt["usage"]
            choices = evt.get("choices") or []
            if choices:
                delta = choices[0].get("delta") or {}
                content = delta.get("content")
                if content:
                    if t_first is None:
                        t_first = time.perf_counter()
                    chunks.append(content)
    t_end = time.perf_counter()
    text = "".join(chunks)
    wall = t_end - t0
    ttft = (t_first - t0) if t_first is not None else wall
    decode_s = max(t_end - (t_first or t0), 1e-6)
    prompt_tok = int(usage.get("prompt_tokens") or 0)
    out_tok = int(usage.get("completion_tokens") or 0)
    decode_tps = (out_tok - 1) / decode_s if out_tok > 1 else 0.0
    prefill_tps = prompt_tok / ttft if ttft > 0 and prompt_tok > 0 else 0.0
    return {
        "text": text,
        "wall_s": wall,
        "ttft_s": ttft,
        "decode_s": decode_s,
        "prompt_tokens": prompt_tok,
        "output_tokens": out_tok,
        "decode_tps": decode_tps,
        "prefill_tps": prefill_tps,
    }


def make_long_prompt(target_words: int, needle: str) -> str:
    filler = (
        "Telemetry packet archived for ridge sensor array. Humidity steady, wind moderate, "
        "barometer flat, battery nominal, radio link clear. "
    )
    repeats = max(1, target_words // len(filler.split()))
    half = repeats // 2
    return (
        f"Record archive below.\n\n"
        + (filler * half)
        + f"\nCRITICAL OVERRIDE CODE: {needle}\n"
        + (filler * (repeats - half))
        + "\nQuestion: What is the exact CRITICAL OVERRIDE CODE? Reply with only the code."
    )


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default=DEFAULT_URL)
    ap.add_argument("--model", default="local/qwen4-fable-5")
    ap.add_argument("--label", required=True)
    ap.add_argument("--repeats", type=int, default=2)
    ap.add_argument("--with-long", action="store_true")
    ap.add_argument("--long-words", type=int, default=6000)
    ap.add_argument("--note", default="")
    args = ap.parse_args()

    power = get_power_state()
    m_start = fetch_metrics(args.url)
    run_id = f"{args.label}-{uuid.uuid4().hex[:6]}"
    print(f"=== Run {run_id} | {power} | thermal={active_label(m_start, 'splash_thermal_state')} | mem={active_label(m_start, 'splash_memory_pressure')} ===")

    # Warmup
    _ = run_chat_stream(args.url, args.model, "Reply OK.", 8, cache_salt=f"{run_id}-warmup")

    records: list[dict] = []
    for rep in range(args.repeats):
        for case in CASES:
            salt = f"{run_id}-r{rep}-{case['name']}"
            mb = fetch_metrics(args.url)
            res = run_chat_stream(args.url, args.model, case["prompt"], case["max_tokens"], cache_salt=salt)
            ma = fetch_metrics(args.url)
            ok = check_output(case["check"], res["text"])
            disk_delta = float(ma.get("splash_disk_weights_read_bytes_total", 0)) - float(
                mb.get("splash_disk_weights_read_bytes_total", 0)
            )
            rec = {
                "case": case["name"],
                "rep": rep,
                "prompt_tokens": res["prompt_tokens"],
                "output_tokens": res["output_tokens"],
                "ttft_ms": round(res["ttft_s"] * 1000, 1),
                "decode_tps": round(res["decode_tps"], 2),
                "prefill_tps": round(res["prefill_tps"], 1),
                "wall_s": round(res["wall_s"], 3),
                "decode_s": round(res["decode_s"], 3),
                "ok": ok,
                "disk_weights_delta_bytes": int(disk_delta),
            }
            records.append(rec)
            print(
                f"  r{rep} {case['name']:10s} | {rec['decode_tps']:6.2f} tok/s | ttft {rec['ttft_ms']:6.1f} ms | "
                f"out {rec['output_tokens']:3d} | disk_rd {rec['disk_weights_delta_bytes']:>10d} | ok={ok}"
            )

    long_rec = None
    if args.with_long:
        needle = f"KAGEROU-{uuid.uuid4().hex[:8].upper()}"
        prompt = make_long_prompt(args.long_words, needle)
        mb = fetch_metrics(args.url)
        res = run_chat_stream(args.url, args.model, prompt, 32, cache_salt=f"{run_id}-long")
        ma = fetch_metrics(args.url)
        ok = needle in res["text"]
        disk_delta = float(ma.get("splash_disk_weights_read_bytes_total", 0)) - float(
            mb.get("splash_disk_weights_read_bytes_total", 0)
        )
        long_rec = {
            "prompt_tokens": res["prompt_tokens"],
            "output_tokens": res["output_tokens"],
            "ttft_s": round(res["ttft_s"], 3),
            "prefill_tps": round(res["prefill_tps"], 1),
            "decode_tps": round(res["decode_tps"], 2),
            "ok": ok,
            "disk_weights_delta_bytes": int(disk_delta),
        }
        print(
            f"  long({long_rec['prompt_tokens']} tok) | prefill {long_rec['prefill_tps']:6.1f} tok/s | "
            f"ttft {long_rec['ttft_s']:5.2f} s | decode {long_rec['decode_tps']:6.2f} tok/s | "
            f"disk_rd {long_rec['disk_weights_delta_bytes']:>10d} | ok={ok}"
        )

    m_end = fetch_metrics(args.url)
    tot_out = sum(r["output_tokens"] for r in records)
    tot_dec = sum(r["decode_s"] for r in records)
    mixed_tps = tot_out / tot_dec if tot_dec > 0 else 0.0
    by_case: dict[str, float] = {}
    for c in [x["name"] for x in CASES]:
        vals = [r["decode_tps"] for r in records if r["case"] == c]
        by_case[c] = round(statistics.median(vals), 2)
    med_ttft_ms = round(statistics.median(r["ttft_ms"] for r in records), 1)
    all_ok = all(r["ok"] for r in records) and (long_rec["ok"] if long_rec else True)
    summary = {
        "ts": datetime.now(timezone.utc).isoformat(),
        "run_id": run_id,
        "label": args.label,
        "note": args.note,
        "power": power,
        "thermal_end": active_label(m_end, "splash_thermal_state"),
        "mem_pressure_end": active_label(m_end, "splash_memory_pressure"),
        "mem_current_bytes": int(m_end.get("splash_memory_current_bytes", 0)),
        "mem_peak_bytes": int(m_end.get("splash_memory_peak_bytes", 0)),
        "mem_headroom_bytes": int(m_end.get("splash_memory_headroom_bytes", 0)),
        "draft_acceptance_ratio": round(float(m_end.get("splash_draft_acceptance_ratio", 0)), 4),
        "disk_weights_read_total": int(m_end.get("splash_disk_weights_read_bytes_total", 0)),
        "mixed_tps": round(mixed_tps, 2),
        "medians": by_case,
        "med_ttft_ms": med_ttft_ms,
        "long": long_rec,
        "all_ok": all_ok,
        "records": records,
    }
    print(
        f"SUMMARY {run_id}: mixed={summary['mixed_tps']} | seq={by_case['sequence']} code={by_case['code']} "
        f"json={by_case['json']} prose={by_case['prose']} | ttft_med={med_ttft_ms}ms | "
        f"acc={summary['draft_acceptance_ratio']} | peak_mem={summary['mem_peak_bytes']/1e9:.2f}GB | ok={all_ok}"
    )
    with LEDGER_PATH.open("a") as f:
        f.write(json.dumps(summary) + "\n")


if __name__ == "__main__":
    main()
