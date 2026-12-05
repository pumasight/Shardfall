#!/bin/bash
# Re-render the voice lines. Usage: tools/voices/render.sh [line_id ...]
# Needs ~/Projects/shardfall-voices (Kokoro venv + model, outside the repo; override with SHARDFALL_VOICE_DIR).
D="${SHARDFALL_VOICE_DIR:-$HOME/Projects/shardfall-voices}"
exec "$D/venv/bin/python" "$(dirname "$0")/render.py" "$@"
