#!/bin/sh
# Shardfall - GPL-3.0-or-later
# Turn a saved replay into an MP4: plays it offscreen (Xvfb) at normal speed and records every frame.
# Usage: tools/export_replay.sh [replay.json | newest] [out.mp4]
# Output default: the game's movie folder (~/Videos/Shardfall). Needs xvfb-run and ffmpeg. Software GL is slow:
# expect a few minutes of work per minute of game. Nothing opens on your own screen.
here="$(cd "$(dirname "$0")/.." && pwd)"
command -v ffmpeg >/dev/null || { echo "export_replay.sh: ffmpeg is not installed (sudo dnf install ffmpeg)" >&2; exit 2; }
export SHARDFALL_EXPORT_REPLAY="${1:-newest}"
[ -n "$2" ] && export SHARDFALL_EXPORT_OUT="$2"
cd "$here" || exit 2
exec "$here/tools/offscreen.sh" godot --path "$here" --fixed-fps 30 --resolution 1280x720 --audio-driver Dummy
