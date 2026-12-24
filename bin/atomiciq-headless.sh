#!/usr/bin/env bash
set -euo pipefail

# Idempotent headless watchdog wrapper for AtomicIQ (/Applications/AtomicIQ.app).

APP_ROOT="/Applications/AtomicIQ.app"
RESOURCES="$APP_ROOT/Contents/Resources"
LAUNCHER="$RESOURCES/launch-atk.sh"
STOPPER="$RESOURCES/stop-atk.sh"
BUILD_MANIFEST="$RESOURCES/atomic-build.json"

if [[ ! -x "$LAUNCHER" ]]; then
  exit 0
fi

# Read installed release_id and effective API port
EXPECTED_RELEASE=""
if [[ -f "$BUILD_MANIFEST" ]]; then
  EXPECTED_RELEASE="$(/usr/bin/python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("release_id",""))' "$BUILD_MANIFEST" 2>/dev/null || true)"
fi

API_PORT="8880"
PORTS_FILE="$HOME/Library/Application Support/ATK/launcher_ports.env"
if [[ -f "$PORTS_FILE" ]]; then
  _p="$(sed -nE 's/^[[:space:]]*(export[[:space:]]+)?(community__api_port|ATOMIC_API_PORT)=[^0-9]*([0-9]+).*$/\3/p' "$PORTS_FILE" | tail -n 1 || true)"
  if [[ -n "$_p" ]]; then
    API_PORT="$_p"
  fi
fi

HEALTH_JSON="$(curl -fsS --max-time 3 "http://127.0.0.1:${API_PORT}/v1/health" 2>/dev/null || true)"
if [[ -n "$HEALTH_JSON" ]]; then
  LIVE_INFO="$(printf '%s' "$HEALTH_JSON" | /usr/bin/python3 -c '
import json, sys
d = json.load(sys.stdin)
b = d.get("build") or {}
print(b.get("release_id", ""), b.get("pid", ""))
' 2>/dev/null || true)"
  LIVE_RELEASE="${LIVE_INFO%% *}"
  LIVE_PID="${LIVE_INFO#* }"

  if [[ -n "$EXPECTED_RELEASE" && "$LIVE_RELEASE" == "$EXPECTED_RELEASE" ]]; then
    exit 0
  fi

  # Restart stale backend cleanly only when GUI desktop shell is absent
  if ! pgrep -f "$APP_ROOT/Contents/MacOS/atomic-desktop" >/dev/null 2>&1; then
    if [[ -x "$STOPPER" ]]; then
      "$STOPPER" || true
    fi
    if [[ "$LIVE_PID" =~ ^[0-9]+$ ]] && kill -0 "$LIVE_PID" 2>/dev/null; then
      kill -TERM "$LIVE_PID" 2>/dev/null || true
      for _ in $(seq 1 15); do
        kill -0 "$LIVE_PID" 2>/dev/null || break
        sleep 1
      done
    fi
  else
    exit 0
  fi
fi

exec "$LAUNCHER"
