#!/bin/bash
# Shardfall - GPL-3.0-or-later
# #149: every campaign mission on every map it allows. Prints one PASS/FAIL line per combination.
# Usage: tools/missionmaps.sh [level ids...]   (default: all). Needs Godot on PATH (or GODOT=...).
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot}"
LEVELS="${*:-$(grep -oE '^\s+[0-9]+: \{' scripts/levels.gd | grep -oE '[0-9]+')}"
export XDG_DATA_HOME="$(mktemp -d)"
for id in $LEVELS; do
	for m in own desert forest river; do
		out=$(SHARDFALL_TEST=missionmap SHARDFALL_TEST_LIMIT=70 SHARDFALL_LEVEL="$id" SHARDFALL_MISSION_MAP="$m" timeout 300 "$GODOT" --headless --path . 2>&1)
		line=$(echo "$out" | grep "^MISSIONMAP" | tail -n 1)
		echo "${line:-FAIL L$id $m no result: $(echo "$out" | grep -m1 'ERROR' | cut -c1-120)}"
	done
done
