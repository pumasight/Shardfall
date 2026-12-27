#!/bin/sh
# Run any command with a PRIVATE X display (Xvfb), so test windows never appear on your screen or touch your mouse.
# Usage: tools/offscreen.sh godot --path . res://tools/sheet.tscn
#        SHARDFALL_TEST=flash SHARDFALL_SHOT=/tmp/a.png tools/offscreen.sh godot --path . --resolution 960x540
# Sets SHARDFALL_OFFSCREEN=1 (the game's display guard, scripts/display_guard.gd, refuses test windows without it).
# Rendering: Godot's Vulkan driver needs a GPU; under Xvfb it falls back to --rendering-driver opengl3 with
# software GL (LIBGL_ALWAYS_SOFTWARE=1, Mesa llvmpipe). Override with OFFSCREEN_DRIVER=vulkan if you have a working one.
# Never falls back to the real display: if Xvfb is missing it stops.
[ $# -gt 0 ] || { echo "usage: tools/offscreen.sh command [args]" >&2; exit 2; }
command -v xvfb-run >/dev/null || { echo "offscreen.sh: xvfb-run not installed; refusing to use the main display" >&2; exit 2; }
export SHARDFALL_OFFSCREEN=1
export LIBGL_ALWAYS_SOFTWARE="${LIBGL_ALWAYS_SOFTWARE:-1}"
# Add the rendering driver flag to a godot command (unless the caller gave one).
case "$1" in
	godot|*/godot)
		cmd="$1"; shift
		case " $* " in *" --rendering-driver "*) ;; *) set -- --rendering-driver "${OFFSCREEN_DRIVER:-opengl3}" "$@" ;; esac
		case " $* " in *" --audio-driver "*) ;; *) set -- --audio-driver Dummy "$@" ;; esac   # hidden runs stay silent
		set -- "$cmd" "$@" ;;
esac
exec xvfb-run -a -s "-screen 0 1920x1080x24" "$@"
