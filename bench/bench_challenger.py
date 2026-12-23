#!/usr/bin/env python3
"""Ephemeral challenger benchmark runner: download -> benchmark -> delete.

Leaves the primary Fable-5 server on :8088 untouched. Runs a challenger model
in an isolated temporary directory on a separate port (default :8092), records
metrics to challengers.jsonl, and always deletes the downloaded weights on exit.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

WORKDIR = Path(__file__).parent
OUT_PATH = WORKDIR / "challengers.jsonl"
SPLASH_ROOT = Path("/Users/randy/Library/Application Support/Splash-M1/1.9.1-m1")
SPLASH_PYTHON = SPLASH_ROOT / "python/bin/python3"


def get_power_state() -> str:
    try:
        out = subprocess.check_output(["pmset", "-g", "batt"], text=True, timeout=5)
        return out.splitlines()[0].strip() if out else "unknown"
    except Exception as exc:
        return f"error:{exc}"


def get_swap_used_mb() -> float:
    try:
        out = subprocess.check_output(["sysctl", "-n", "vm.swapusage"], text=True, timeout=5)
        for token in out.split():
            if token.endswith("M") and "used" not in token:
                pass
        import re
        m = re.search(r"used\s*=\s*([0-9.]+)M", out)
        return float(m.group(1)) if m else -1.0
    except Exception:
        return -1.0


def wait_ready(url: str, proc: subprocess.Popen, timeout_s: int = 300) -> bool:
    deadline = time.time() + timeout_s
    while time.time() < deadline:
        if proc.poll() is not None:
            return False
        try:
            with urllib.request.urlopen(f"{url}/health", timeout=3) as resp:
                if resp.status == 200:
                    return True
        except Exception:
            pass
        time.sleep(1)
    return False


def stop_proc(proc: subprocess.Popen | None) -> None:
    if proc is None or proc.poll() is not None:
        return
    try:
        os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
    except Exception:
        proc.terminate()
    try:
        proc.wait(timeout=20)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
        except Exception:
            proc.kill()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True, help="Model ID for Splash launcher, e.g. owner/repo:Q3_K_M")
    ap.add_argument("--port", type=int, default=8092)
    ap.add_argument("--max-memory", default="18G", help="Memory cap so challenger won't starve Fable-5")
    ap.add_argument("--max-context", default="32768")
    ap.add_argument("--repeats", type=int, default=2)
    ap.add_argument("--allow-battery", action="store_true")
    ap.add_argument("--max-swap-mb", type=float, default=2048.0)
    ap.add_argument("--dry-run", action="store_true", help="Print plan without downloading or launching")
    args = ap.parse_args()

    power = get_power_state()
    swap_mb = get_swap_used_mb()
    print(f"Pre-check | power='{power}' | swap_used={swap_mb:.1f} MB | challenger={args.model} | port={args.port}")

    if not args.dry_run:
        if "AC Power" not in power and not args.allow_battery:
            sys.exit("Refusing to run on battery power (pass --allow-battery to override).")
        if swap_mb > args.max_swap_mb:
            sys.exit(f"Refusing to run: swap used ({swap_mb:.1f} MB) exceeds --max-swap-mb ({args.max_swap_mb} MB).")

    if args.dry_run:
        print("DRY RUN OK — would stage weights in temp dir, launch Splash-M1 on isolated port, run bench.py, stop server, and delete temp dir.")
        return

    stage_dir = Path(tempfile.mkdtemp(prefix="kagerou-challenger-"))
    log_path = WORKDIR / "configs" / f"challenger-{args.port}.log"
    log_path.parent.mkdir(parents=True, exist_ok=True)
    proc: subprocess.Popen | None = None
    url = f"http://127.0.0.1:{args.port}"
    try:
        cmd = [
            str(SPLASH_PYTHON), "-u", "-m", "install.launcher", "serve",
            "--model", args.model,
            "--host", "127.0.0.1",
            "--port", str(args.port),
            "--max-memory", args.max_memory,
            "--max-context", args.max_context,
            "--idle-release", "off",
            "--default-reasoning-effort", "none",
            "--max-cache-disk", "0",
        ]
        env = os.environ.copy()
        env["HF_HOME"] = str(stage_dir / "hf")
        env["SPLASH_CACHE_DIR"] = str(stage_dir / "splash-cache")
        print(f"Staging in {stage_dir} (log: {log_path})")
        with log_path.open("w") as logf:
            proc = subprocess.Popen(
                cmd,
                cwd=str(SPLASH_ROOT),
                env=env,
                stdout=logf,
                stderr=subprocess.STDOUT,
                start_new_session=True,
            )
        if not wait_ready(url, proc):
            tail = log_path.read_text(errors="replace").splitlines()[-30:]
            raise RuntimeError("Challenger failed to start:\n" + "\n".join(tail))

        label = "chal-" + args.model.replace("/", "_").replace(":", "_")
        bench_cmd = [
            sys.executable, str(WORKDIR / "bench.py"),
            "--url", url,
            "--model", args.model,
            "--label", label,
            "--repeats", str(args.repeats),
            "--note", f"ephemeral challenger max_mem={args.max_memory}",
        ]
        subprocess.run(bench_cmd, check=True)
        entry = {
            "ts": datetime.now(timezone.utc).isoformat(),
            "model": args.model,
            "port": args.port,
            "max_memory": args.max_memory,
            "power": power,
            "swap_before_mb": swap_mb,
            "status": "completed",
        }
        with OUT_PATH.open("a") as f:
            f.write(json.dumps(entry) + "\n")
    finally:
        print("Cleaning up challenger server and temporary weights...")
        stop_proc(proc)
        shutil.rmtree(stage_dir, ignore_errors=True)
        print(f"Deleted staging dir {stage_dir}")


if __name__ == "__main__":
    main()
