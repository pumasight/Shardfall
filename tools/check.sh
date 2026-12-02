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
step keymap KEYMAP       # #97 part 2a: the controls table has no duplicate keys

# #96: a game saved and loaded mid-run must end with the same state as an uninterrupted run (same seed).
# Two runs; their rounded state hashes ("CONT DONE frame=N hash=H") must match.
contstep() {
	a=$(SHARDFALL_TEST=saveloadcont ROUNDTRIP=0 SHARDFALL_SEED=7 timeout 600 "$GODOT" --headless --path . 2>&1)
	b=$(SHARDFALL_TEST=saveloadcont ROUNDTRIP=1 SHARDFALL_SEED=7 timeout 600 "$GODOT" --headless --path . 2>&1)
	ha=$(echo "$a" | sed -n 's/^CONT DONE .*hash=\(-*[0-9]*\).*/\1/p' | head -1)
	hb=$(echo "$b" | sed -n 's/^CONT DONE .*hash=\(-*[0-9]*\).*/\1/p' | head -1)
	if [ -n "$ha" ] && [ "$ha" = "$hb" ] && ! echo "$a$b" | grep -q "SCRIPT ERROR"; then
		echo "PASS saveloadcont"
	else
		echo "FAIL saveloadcont (plain=$ha roundtrip=$hb)"
		echo "$a$b" | grep -E "^CONT|SCRIPT ERROR" | head -6
		fail=1
	fi
}
contstep
exit $fail
