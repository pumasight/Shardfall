#!/bin/sh
# Shardfall - GPL-3.0-or-later
# Test for the replay movie export (#159): a 120-frame replay must become a playable MP4 (about 7 s: 4 s game + 5 s result tail
# at 30 fps is 210 frames). Runs on Xvfb through export_replay.sh; takes about a minute. Prints PASS/FAIL.
here="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
printf '{"cmds":[],"frames":120,"hashes":{},"level_id":0,"map":"","seed":"7","speeds":[],"start_speed":1.0,"version":1}' > "$tmp/short.json"
timeout 480 "$here/tools/export_replay.sh" "$tmp/short.json" "$tmp/out.mp4" > "$tmp/log.txt" 2>&1
dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$tmp/out.mp4" 2>/dev/null)
if grep -q '^EXPORT PASS' "$tmp/log.txt" && [ -n "$dur" ] && [ "${dur%.*}" -ge 5 ]; then
	echo "PASS export: movie of $dur s"
else
	echo "FAIL export"; grep -i export "$tmp/log.txt" | tail -3; exit 1
fi
