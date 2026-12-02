#!/bin/sh
# Shardfall checks, run from anywhere: tools/check.sh
# Each step runs one headless SHARDFALL_TEST mode and looks for its PASS line. Exit 1 if any step fails.
# Set GODOT=/path/to/godot if "godot" is not on PATH.
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.." || exit 1
fail=0

step() { # step <test mode> <marker printed at the start of the result line>
	out=$(SHARDFALL_TEST="$1" timeout 600 "$GODOT" --headless --path . 2>&1)
	if echo "$out" | grep -q "^$2 PASS" && ! echo "$out" | grep -q "SCRIPT ERROR"; then
		echo "PASS $1"
	else
		echo "FAIL $1"
		echo "$out" | grep -E "^$2|SCRIPT ERROR" | head -5
		fail=1
	fi
}

step saveload SAVELOAD   # #96: every saved system survives save + load
step save SAVE           # #59: scalar save/load
exit $fail
