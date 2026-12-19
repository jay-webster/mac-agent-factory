#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$HOME/.lmstudio/bin:$PATH"

LMS_PORT="${LMS_PORT:-1234}"
LMS_MODEL="${LMS_MODEL:-qwen/qwen4-35b-a3b}"
LMS_CTX="${LMS_CTX:-65536}"

lms server start --port "$LMS_PORT" || true
if ! lms ps 2>/dev/null | grep -q "$LMS_MODEL"; then
  lms load "$LMS_MODEL" -c "$LMS_CTX" --speculative-draft-mtp --gpu max -y || true
fi
