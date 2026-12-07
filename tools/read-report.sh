#!/bin/sh
# Shardfall - GPL-3.0-or-later
# Job change #176: read a "Report a problem" folder in plain words.
# Usage: tools/read-report.sh <folder>    (folders live in ~/Documents/Shardfall Reports/)
# Prints the note, the summary, the player's orders from the replay (with game seconds), the messages,
# errors found in the Godot log, then plays the replay headless and says whether it reproduces (no divergence).
dir="$1"
[ -d "$dir" ] || { echo "usage: $0 <report folder>" >&2; exit 2; }
here="$(cd "$(dirname "$0")/.." && pwd)"
echo "=== NOTE ==="; cat "$dir/note.txt" 2>/dev/null
echo; echo "=== SUMMARY ==="; cat "$dir/summary.txt" 2>/dev/null
if [ -f "$dir/replay.json" ]; then
  echo; echo "=== PLAYER ORDERS (replay) ==="
  python3 -I - "$dir/replay.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
print("recorded %d sim frames (%.0f s), seed %r, level %s, %d orders" % (d.get("frames", 0), d.get("frames", 0) / 60.0, d.get("seed"), d.get("level_id"), len(d.get("cmds", []))))
for c in d.get("cmds", [])[-60:]:
    extra = c.get("kind") or c.get("pos") or c.get("c0") or ""
    print("  %6.1f s  %-10s units=%s %s" % (c["f"] / 60.0, c.get("type"), len(c.get("units", [])), extra))
for f, s in d.get("speeds", []):
    print("  %6.1f s  speed %sx" % (f / 60.0, s))
PY
fi
echo; echo "=== MESSAGES (newest 60) ==="; tail -n 60 "$dir/messages.txt" 2>/dev/null
echo; echo "=== VOICE LOG (last 20) ==="; tail -n 20 "$dir/voice.log" 2>/dev/null
echo; echo "=== ERRORS IN GODOT LOG ==="; grep -E "ERROR|SCRIPT ERROR|WARNING" "$dir/godot.log" 2>/dev/null | tail -n 30
if [ -f "$dir/replay.json" ] && command -v godot >/dev/null; then
  echo; echo "=== REPLAY PLAYBACK (headless; stops at 7200 frames) ==="
  seed=$(python3 -I -c "import json,sys;print(json.load(open(sys.argv[1])).get('seed',''))" "$dir/replay.json")
  cd "$here" && SHARDFALL_SEED="$seed" SHARDFALL_TEST=replay SHARDFALL_REPLAY_MODE=play SHARDFALL_REPLAY_FILE="$dir/replay.json" \
    timeout 300 godot --headless --path . 2>&1 | grep -E "REPLAY|SCRIPT ERROR|ERROR" | tail -n 10
fi
