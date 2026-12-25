#!/usr/bin/env python3
"""Phase 3: Measure real model unload, load, switching latency, TTFT, and RAM residency
between local Fable-5 (Q4_K_M) and Agent-Venus-35BA3B (Q4_K_M) on Splash-M1 1.9.1-m1.

Always restores the live Fable-5 LaunchAgent on :8088 in a finally block.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import time
import urllib.request
from pathlib import Path

PLIST = "/Users/randy/Library/LaunchAgents/com.randy.splash-fable.plist"
SPLASH_ROOT = "/Users/randy/Library/Application Support/Splash-M1/1.9.1-m1"
PYTHON = f"{SPLASH_ROOT}/python/bin/python3"
FABLE_DIR = "/Users/randy/Models/Qwen4-Fable5-Splash/splash-split"
FABLE_DRAFT = "/Users/randy/Models/Qwen4-Fable5-Splash/draft"
VENUS_DIR = "/Users/randy/Models/Agent-Venus-35BA3B"


def http_get_json(url: str, timeout: float = 5.0) -> dict:
    with urllib.request.urlopen(url, timeout=timeout) as r:
        return json.loads(r.read().decode("utf-8"))


def first_token_ms(port: int, model: str) -> tuple[float, str]:
    body = {
        "model": model,
        "messages": [{"role": "user", "content": "Say ok"}],
        "max_tokens": 8,
        "temperature": 0.0,
    }
    req = urllib.request.Request(
        f"http://127.0.0.1:{port}/v1/chat/completions",
        data=json.dumps(body).encode("utf-8"),
        headers={"Content-Type": "application/json"},
    )
    t0 = time.perf_counter()
    with urllib.request.urlopen(req, timeout=120) as r:
        data = json.loads(r.read().decode("utf-8"))
    ms = (time.perf_counter() - t0) * 1000.0
    text = (data["choices"][0]["message"].get("content") or "").strip()
    return ms, text


def port_pids(port: int) -> list[int]:
    out = subprocess.run(
        ["lsof", f"-tiTCP:{port}", "-sTCP:LISTEN"],
        capture_output=True, text=True
    ).stdout.strip()
    return [int(x) for x in out.splitlines() if x.strip().isdigit()]


def stop_port(port: int, bootout_plist: bool = False) -> float:
    t0 = time.perf_counter()
    if bootout_plist:
        uid = os.getuid()
        subprocess.run(["launchctl", "bootout", f"gui/{uid}", PLIST], capture_output=True)
    for pid in port_pids(port):
        subprocess.run(["kill", "-TERM", str(pid)], capture_output=True)
    for _ in range(120):
        if not port_pids(port):
            break
        time.sleep(0.25)
    for pid in port_pids(port):
        subprocess.run(["kill", "-KILL", str(pid)], capture_output=True)
    return (time.perf_counter() - t0) * 1000.0


def wait_ready(port: int, expected_model: str, timeout_s: float = 180.0) -> tuple[float, dict]:
    t0 = time.perf_counter()
    while (time.perf_counter() - t0) < timeout_s:
        try:
            models = http_get_json(f"http://127.0.0.1:{port}/v1/models", timeout=2.0)
            ids = [d.get("id", "") for d in models.get("data", [])]
            if any(expected_model in i for i in ids):
                status = http_get_json(f"http://127.0.0.1:{port}/status", timeout=3.0)
                if status.get("ready"):
                    return (time.perf_counter() - t0) * 1000.0, status
        except Exception:
            pass
        time.sleep(0.25)
    raise TimeoutError(f"Timed out waiting for {expected_model} on :{port}")


def launch_splash_direct(alias: str, model_dir: str, draft_dir: str, port: int, log_path: Path) -> subprocess.Popen:
    cmd = [
        PYTHON, "-u", "-m", "install.launcher", "serve",
        "--model", alias,
        "--served-model-name", alias,
        "--model-dir", model_dir,
        "--draft-model", draft_dir,
        "--offline",
        "--language-only",
        "--host", "127.0.0.1",
        "--port", str(port),
        "--max-memory", "44G",
        "--max-context", "1048576",
        "--ple-memory", "off",
        "--kv-format", "nvfp4",
        "--state-format", "bf16",
        "--idle-release", "off",
        "--default-reasoning-effort", "none",
    ]
    log_f = log_path.open("w")
    return subprocess.Popen(cmd, cwd=SPLASH_ROOT, stdout=log_f, stderr=subprocess.STDOUT)


def restore_fable_launchagent(port: int = 8088) -> tuple[float, dict]:
    uid = os.getuid()
    t0 = time.perf_counter()
    subprocess.run(["launchctl", "bootstrap", f"gui/{uid}", PLIST], capture_output=True)
    subprocess.run(["launchctl", "kickstart", "-k", f"gui/{uid}/com.randy.splash-fable"], capture_output=True)
    ready_ms, status = wait_ready(port, "fable", timeout_s=180.0)
    return (time.perf_counter() - t0) * 1000.0, status


def status_summary(st: dict) -> dict:
    m = st.get("memory_plan", {}).get("model", {})
    mm = m.get("memory", {})
    return {
        "current_bytes": mm.get("current_bytes", 0),
        "target_weights_bytes": mm.get("target_weights_bytes", 0),
        "streamed_table_bytes": mm.get("streamed_table_bytes", 0),
        "memory_pressure": st.get("memory_pressure"),
        "thermal_state": st.get("thermal_state"),
        "kv_format": st.get("identity", {}).get("kv", {}).get("format"),
        "state_format": m.get("state_format"),
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8088)
    ap.add_argument("--json-out", type=Path, required=True)
    args = ap.parse_args()

    power = subprocess.run(["pmset", "-g", "batt"], capture_output=True, text=True).stdout.splitlines()[0].strip()
    events: list[dict] = []
    proc: subprocess.Popen | None = None
    need_restore = False
    tmp_log = Path("/tmp/kagerou-lifecycle-venus.log")

    try:
        # 1. Baseline live Fable-5 check
        init_st = http_get_json(f"http://127.0.0.1:{args.port}/status")
        init_ms, init_txt = first_token_ms(args.port, "local/qwen4-fable-5")
        events.append({"step": "baseline_fable5", "first_req_ms": round(init_ms, 1), "reply": init_txt, "status": status_summary(init_st)})
        print(f"[1] Baseline Fable-5 ready | req={init_ms:.1f} ms | cur={status_summary(init_st)['current_bytes']/1e9:.2f} GB")

        # 2. Switch Fable-5 -> Agent-Venus-35BA3B (non-resident switch!)
        need_restore = True
        sw_start = time.perf_counter()
        unload_fable_ms = stop_port(args.port, bootout_plist=True)
        proc = launch_splash_direct("local/agent-venus-35b-a3b", VENUS_DIR, FABLE_DRAFT, args.port, tmp_log)
        load_venus_ms, venus_st = wait_ready(args.port, "agent-venus")
        total_f2v_ms = (time.perf_counter() - sw_start) * 1000.0
        venus_req_ms, venus_txt = first_token_ms(args.port, "local/agent-venus-35b-a3b")
        events.append({
            "step": "switch_fable5_to_venus",
            "unload_ms": round(unload_fable_ms, 1),
            "load_ready_ms": round(load_venus_ms, 1),
            "total_switch_ms": round(total_f2v_ms, 1),
            "first_req_ms": round(venus_req_ms, 1),
            "reply": venus_txt,
            "status": status_summary(venus_st),
        })
        print(f"[2] Fable-5 -> Venus | unload={unload_fable_ms:.1f} ms | load={load_venus_ms:.1f} ms | total={total_f2v_ms/1000:.2f} s | first_req={venus_req_ms:.1f} ms")

        # 3. Warm reload test: unload Venus -> reload Venus immediately (OS page cache warm!)
        unload_v_ms = stop_port(args.port, bootout_plist=False)
        if proc:
            proc.wait(timeout=10)
            proc = None
        w_start = time.perf_counter()
        proc = launch_splash_direct("local/agent-venus-35b-a3b", VENUS_DIR, FABLE_DRAFT, args.port, tmp_log)
        warm_venus_ms, venus_st2 = wait_ready(args.port, "agent-venus")
        warm_req_ms, _ = first_token_ms(args.port, "local/agent-venus-35b-a3b")
        events.append({
            "step": "warm_reload_venus",
            "unload_ms": round(unload_v_ms, 1),
            "load_ready_ms": round(warm_venus_ms, 1),
            "first_req_ms": round(warm_req_ms, 1),
            "status": status_summary(venus_st2),
        })
        print(f"[3] Warm reload Venus | unload={unload_v_ms:.1f} ms | load={warm_venus_ms:.1f} ms | first_req={warm_req_ms:.1f} ms")

        # 4. Switch Agent-Venus-35BA3B -> Fable-5 (LaunchAgent restore)
        sw2_start = time.perf_counter()
        unload_v2_ms = stop_port(args.port, bootout_plist=False)
        if proc:
            proc.wait(timeout=10)
            proc = None
        restore_ms, fable_st2 = restore_fable_launchagent(args.port)
        total_v2f_ms = (time.perf_counter() - sw2_start) * 1000.0
        fable_req2_ms, fable_txt2 = first_token_ms(args.port, "local/qwen4-fable-5")
        need_restore = False
        events.append({
            "step": "switch_venus_to_fable5",
            "unload_ms": round(unload_v2_ms, 1),
            "load_ready_ms": round(restore_ms, 1),
            "total_switch_ms": round(total_v2f_ms, 1),
            "first_req_ms": round(fable_req2_ms, 1),
            "reply": fable_txt2,
            "status": status_summary(fable_st2),
        })
        print(f"[4] Venus -> Fable-5 | unload={unload_v2_ms:.1f} ms | load={restore_ms:.1f} ms | total={total_v2f_ms/1000:.2f} s | first_req={fable_req2_ms:.1f} ms")

    finally:
        if proc is not None and proc.poll() is None:
            stop_port(args.port, bootout_plist=False)
            try:
                proc.wait(timeout=10)
            except Exception:
                proc.kill()
        if need_restore:
            print("[Cleanup] Restoring Fable-5 LaunchAgent on :8088...")
            restore_fable_launchagent(args.port)

    report = {"power": power, "engine": "Splash-M1 1.9.1-m1 (E8)", "events": events}
    args.json_out.parent.mkdir(parents=True, exist_ok=True)
    args.json_out.write_text(json.dumps(report, indent=2) + "\n")
    print(f"Saved Phase 3 lifecycle report to {args.json_out}")


if __name__ == "__main__":
    main()
