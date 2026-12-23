#!/usr/bin/env bash
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "Usage: $0 <label> [extra splash server args...]"
  exit 1
fi

LABEL="$1"
shift
EXTRA_ARGS=("$@")

WORKDIR="/Users/randy/.gemini/antigravity/scratch/kagerou-hillclimb"
LOGDIR="$WORKDIR/configs"
mkdir -p "$LOGDIR"
LOGFILE="$LOGDIR/${LABEL}.log"
PYTHON="/Users/randy/Library/Application Support/Splash-M1/1.9.1-m1/python/bin/python3"
SPLASH_ROOT="/Users/randy/Library/Application Support/Splash-M1/1.9.1-m1"
MODEL_DIR="/Users/randy/Library/Application Support/Splash/models/.resolved/8da650e4e86da8e38486f29085094eef8c371ad2a49ed779c1a112b3e68ddf05"
BINARY="$SPLASH_ROOT/engine/splash"
SERVE_RECORD="/Users/randy/Library/Application Support/Splash/runtime/serve-8088.json"
PORT=8088

echo "=== [$LABEL] Stopping existing :$PORT listener gracefully ==="
OLD_PIDS=$(lsof -tiTCP:$PORT -sTCP:LISTEN 2>/dev/null || true)
if [ -n "$OLD_PIDS" ]; then
  echo "Sending SIGTERM to PID(s): $OLD_PIDS"
  for p in $OLD_PIDS; do
    kill -TERM "$p" 2>/dev/null || true
  done
  for i in $(seq 1 60); do
    STILL=$(lsof -tiTCP:$PORT -sTCP:LISTEN 2>/dev/null || true)
    if [ -z "$STILL" ]; then
      break
    fi
    sleep 0.5
  done
fi

if [ -n "$(lsof -tiTCP:$PORT -sTCP:LISTEN 2>/dev/null || true)" ]; then
  echo "ERROR: port $PORT is still occupied!"
  exit 1
fi
sleep 1

echo "=== [$LABEL] Launching Splash-M1 with: ${EXTRA_ARGS[*]:-<default>} ==="
PYTHONPATH="$SPLASH_ROOT" nohup "$PYTHON" -u -P -m server.server \
  "$MODEL_DIR" \
  --model local/qwen4-fable-5 \
  --binary "$BINARY" \
  --port "$PORT" \
  --serve-record "$SERVE_RECORD" \
  --idle-release=off \
  --served-model-name=qwen4-fable-5 \
  --served-model-name=local \
  --served-model-name=claude-sonnet-4-5 \
  --default-reasoning-effort=none \
  "${EXTRA_ARGS[@]}" >"$LOGFILE" 2>&1 &
NEW_PID=$!
echo "Launched PID $NEW_PID (log: $LOGFILE)"

READY=0
for i in $(seq 1 180); do
  if ! kill -0 "$NEW_PID" 2>/dev/null; then
    echo "ERROR: server exited early! Tail of $LOGFILE:"
    tail -n 30 "$LOGFILE"
    exit 1
  fi
  if curl -sf "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; then
    READY=1
    break
  fi
  sleep 1
done

if [ "$READY" -ne 1 ]; then
  echo "ERROR: server did not become ready within 180s. Tail of $LOGFILE:"
  tail -n 30 "$LOGFILE"
  exit 1
fi

echo "=== [$LABEL] Server ready! Verified /status ==="
curl -sS "http://127.0.0.1:$PORT/status" | python3 -c "
import json, sys
d = json.load(sys.stdin)
mp = d.get('memory_plan', {})
m = mp.get('model', {})
mm = m.get('memory', {})
print('  kv_format:', d.get('identity',{}).get('kv',{}).get('format'))
print('  state_format:', m.get('state_format'))
print('  hard_budget_bytes:', mm.get('hard_budget_bytes'))
print('  fixed_runtime_bytes:', mm.get('fixed_runtime_bytes'))
print('  streamed_table_bytes:', mm.get('streamed_table_bytes'))
print('  kv_capacity_tokens:', mm.get('kv_capacity_tokens'))
print('  resident_context:', mm.get('context_bounds',{}).get('resident'))
print('  concurrent_requests:', mm.get('concurrent_requests'))
"

echo "=== [$LABEL] Running benchmark ==="
python3 "$WORKDIR/bench.py" --label "$LABEL" --repeats 2 --with-long --long-words 3000 --note "${EXTRA_ARGS[*]:-default}"
