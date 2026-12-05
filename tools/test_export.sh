#!/bin/sh
# Shardfall - GPL-3.0-or-later
# #159 test: a short replay (300 sim frames, 5 s + 5 s of tail) exports to a playable 720p H.264 file of about 10 s.
# Slow (software GL, about 1-2 minutes), so it is not part of check.sh. Prints EXPORTMOVIE PASS/FAIL.
here="$(cd "$(dirname "$0")/.." && pwd)"
d="$(mktemp -d)"; trap 'rm -rf "$d"' EXIT
echo '{"seed": "7", "level_id": 0, "start_speed": 1.0, "frames": 300, "speeds": [], "cmds": [], "hashes": {}}' > "$d/r.json"
"$here/tools/export_replay.sh" "$d/r.json" "$d/out.mp4" > "$d/log.txt" 2>&1
info="$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,height:format=duration -of default=nw=1 "$d/out.mp4" 2>&1)"
dur="$(echo "$info" | sed -n 's/^duration=//p')"
if grep -aq "EXPORT PASS" "$d/log.txt" && echo "$info" | grep -q "codec_name=h264" && echo "$info" | grep -q "height=720" \
   && awk -v t="$dur" 'BEGIN{exit !(t>8 && t<12)}'; then echo "EXPORTMOVIE PASS duration=$dur"; else echo "EXPORTMOVIE FAIL $info"; tail -3 "$d/log.txt"; exit 1; fi
