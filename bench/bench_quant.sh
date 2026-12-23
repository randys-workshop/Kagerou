#!/usr/bin/env bash
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "Usage: $0 <QUANT> (e.g. Q3_K_M | IQ4_XS | IQ2_XS | IQ2_XXS)"
  exit 1
fi

QUANT="$1"
REPO="banyohavlusu23/Qwen4-35B-A3B-Fable-5-Coding-Distilled-GGUF"
FILENAME="Qwen4-35B-A3B-Fable-5-Coding-Distilled-GGUF-${QUANT}.gguf"
URL="https://huggingface.co/${REPO}/resolve/main/${FILENAME}"
STAGE="/tmp/kagerou-quant-${QUANT}"
LOCAL_PLE="/Users/randy/Models/Qwen4-Fable5-Splash/splash-split/Qwen4-35B-A3B-Fable-5-Coding-Distilled-GGUF-Q4_K_M-00002-of-00002.gguf"
LOCAL_DRAFT="/Users/randy/Models/Qwen4-Fable5-Splash/draft"
PLIST="/Users/randy/Library/LaunchAgents/com.randy.splash-fable.plist"
SPLASH_ROOT="/Users/randy/Library/Application Support/Splash-M1/1.9.1-m1"
PYTHON="$SPLASH_ROOT/python/bin/python3"
WORKDIR="/Users/randy/Development/Kagerou/bench"
PORT=8094
ORIG_PORT=8088
SERVE_PID=""
STOPPED_AGENT=0

cleanup() {
  echo "=== [$QUANT] Cleanup ==="
  if [ -f "$STAGE/server.log" ]; then
    tail -n 20 "$STAGE/server.log" || true
  fi
  if [ -n "$SERVE_PID" ] && kill -0 "$SERVE_PID" 2>/dev/null; then
    kill -TERM "$SERVE_PID" 2>/dev/null || true
    for _ in $(seq 1 40); do
      kill -0 "$SERVE_PID" 2>/dev/null || break
      sleep 0.5
    done
  fi
  rm -rf "$STAGE"
  echo "Deleted $STAGE"
  if [ "$STOPPED_AGENT" -eq 1 ]; then
    echo "Restoring live Fable-5 Q4_K_M LaunchAgent..."
    launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null || launchctl kickstart -k "gui/$(id -u)/com.randy.splash-fable" 2>/dev/null || true
    for _ in $(seq 1 90); do
      if curl -sf "http://127.0.0.1:$ORIG_PORT/health" >/dev/null 2>&1; then
        curl -sS "http://127.0.0.1:$ORIG_PORT/status" | python3 -c "
import json, sys
d = json.load(sys.stdin)
m = d['memory_plan']['model']
mm = m['memory']
print('RESTORED Q4_K_M :8088 -> ready:', d['ready'], '| kv:', d['identity']['kv']['format'], '| state:', m['state_format'], '| streamed:', mm['streamed_table_bytes'])
" || true
        break
      fi
      sleep 1
    done
  fi
}
trap cleanup EXIT

echo "=== [$QUANT] 1. Downloading $FILENAME ==="
rm -rf "$STAGE"
mkdir -p "$STAGE/model"
RAW_SHARD="$STAGE/raw.gguf"
SHARD1="$STAGE/model/Qwen4-35B-A3B-Fable-5-Coding-Distilled-GGUF-${QUANT}-00001-of-00002.gguf"
SHARD2="$STAGE/model/Qwen4-35B-A3B-Fable-5-Coding-Distilled-GGUF-${QUANT}-00002-of-00002.gguf"
curl -fL --retry 3 -o "$RAW_SHARD" "$URL"
echo "=== [$QUANT] 1b. Injecting split.count=2 / split.no=0 header ==="
python3 "$WORKDIR/patch_gguf_split.py" "$RAW_SHARD" "$SHARD1"
rm -f "$RAW_SHARD"
ls -lh "$SHARD1"

# Read-only symlink to local 11.52 GB PLE shard as shard 2 of 2
ln -s "$LOCAL_PLE" "$SHARD2"

echo "=== [$QUANT] 2. Temporarily stopping Q4_K_M (:8088) for uncontended AC benchmark ==="
launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null || true
OLD_PIDS=$(lsof -tiTCP:$ORIG_PORT -sTCP:LISTEN 2>/dev/null || true)
if [ -n "$OLD_PIDS" ]; then
  echo "Stopping existing :$ORIG_PORT listener PID(s): $OLD_PIDS"
  for p in $OLD_PIDS; do kill -TERM "$p" 2>/dev/null || true; done
  for _ in $(seq 1 60); do
    [ -z "$(lsof -tiTCP:$ORIG_PORT -sTCP:LISTEN 2>/dev/null || true)" ] && break
    sleep 0.5
  done
fi
STOPPED_AGENT=1
sleep 2

echo "=== [$QUANT] 3. Launching Splash-M1 with E8 recipe ==="
LOGFILE="$STAGE/server.log"
(cd "$SPLASH_ROOT" && exec "$PYTHON" -u -m install.launcher serve \
  --model "local/fable5-${QUANT}" \
  --served-model-name "local/fable5-${QUANT}" \
  --model-dir "$STAGE/model" \
  --draft-model "$LOCAL_DRAFT" \
  --offline \
  --language-only \
  --host 127.0.0.1 \
  --port "$PORT" \
  --max-memory 44G \
  --max-context 1048576 \
  --ple-memory off \
  --kv-format nvfp4 \
  --state-format bf16 \
  --idle-release off \
  --default-reasoning-effort none) >"$LOGFILE" 2>&1 &
SERVE_PID=$!

READY=0
for _ in $(seq 1 180); do
  if ! kill -0 "$SERVE_PID" 2>/dev/null; then
    echo "ERROR: Splash exited early! Last 40 lines:"
    tail -n 40 "$LOGFILE"
    exit 1
  fi
  if curl -sf "http://127.0.0.1:$PORT/v1/models" 2>/dev/null | grep -q "fable5-${QUANT}"; then
    READY=1
    break
  fi
  sleep 1
done
if [ "$READY" -ne 1 ]; then
  echo "ERROR: Timed out waiting for /v1/models to advertise fable5-${QUANT}"
  tail -n 40 "$LOGFILE"
  exit 1
fi
echo "=== [$QUANT] Verified /status ==="
curl -sS "http://127.0.0.1:$PORT/status" | python3 -c "
import json, sys
d = json.load(sys.stdin)
m = d['memory_plan']['model']
mm = m['memory']
print('  kv:', d['identity']['kv']['format'], '| state:', m['state_format'], '| target_weights_bytes:', mm['target_weights_bytes'], '| streamed_table_bytes:', mm['streamed_table_bytes'])
"

echo "=== [$QUANT] 4. Running benchmark (repeats=3 + 15K needle) ==="
python3 "$WORKDIR/bench.py" \
  --url "http://127.0.0.1:$PORT" \
  --model "local/fable5-${QUANT}" \
  --label "Q-${QUANT}-E8" \
  --repeats 3 \
  --with-long \
  --long-words 10000 \
  --note "Ephemeral quant test ${QUANT} with E8 recipe"
