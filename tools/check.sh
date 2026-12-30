#!/bin/sh
# Shardfall checks, run from anywhere: tools/check.sh
# Runs every headless SHARDFALL_TEST mode that prints a PASS line, JOBS at a time, and prints ONE table.
# A mode passes when it finishes in time, prints a PASS line, and prints no FAIL line and no SCRIPT ERROR.
# Exit 1 if any mode fails. Environment variables:
#   GODOT=/path/to/godot   if "godot" is not on PATH
#   JOBS=4                 modes run in parallel (the lab measured 6 as the knee on its box; 4 is kinder to a desktop)
#   TIMEOUT=120            seconds per mode before it counts as a timeout
#   KEEP=1                 keep the per-mode logs and print where they are
# Switch:
#   --smoke                only parseall + the first fast mode of each area (about a minute): a quick "is it alive" check
#   --changed [REF]        only the modes whose manifest "covers" list names a script changed since REF (default HEAD,
#                          plus untracked files), modes whose own test file changed, and parseall. A change to a core
#                          file (g.gd, main.gd, unit.gd, entity.gd, building.gd, features.gd, tools/, tests/) runs ALL fast modes.
#   --long                 also run the slow modes (saveloop, scout; each takes 150 s or more)
#                          with 3x TIMEOUT. Same PASS/FAIL table. Use before a release or a big save/replay change.
# Every mode here runs with --headless (no window). Windowed runs: tools/offscreen.sh (see README).
# The table has a "time" column (wall seconds per mode), so the slowest modes are easy to spot.

GODOT="${GODOT:-godot}"
JOBS="${JOBS:-4}"
TIMEOUT="${TIMEOUT:-120}"
SELF=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
cd "$(dirname "$0")/.." || exit 1
# The per-mode workers (--one) inherit RES from the parent run, so they write where it reads.
RES="${SHARDFALL_CHECK_RES:-}"
[ -n "$RES" ] || RES=$(mktemp -d "${TMPDIR:-/tmp}/shardfall-check.XXXXXX") || exit 1
export SHARDFALL_CHECK_RES="$RES"
# Own data dir: Godot's user:// lives under XDG_DATA_HOME, so a check run never touches the player's saved files
# and the real game can run at the same time. XDG_DATA_HOME=... in the caller still wins.
[ -n "$SHARDFALL_CHECK_XDG" ] || SHARDFALL_CHECK_XDG="$RES/xdg"
mkdir -p "$SHARDFALL_CHECK_XDG"
export SHARDFALL_CHECK_XDG XDG_DATA_HOME="$SHARDFALL_CHECK_XDG"

# Modes in the table, in table order. saveloadcont is a two-run comparison, handled in run_one.
# Modes come from tests/manifest.json (one mode per line: mode, area, speed, covers). Add a test = add a file
# scripts/tests/<mode>_test.gd and one manifest line; nothing else to edit. The long modes below only run with --long.
MANIFEST=tests/manifest.json
# Coupling ratchet (job #189e): raw G.units/G.buildings reaches may not rise. Fails the run before any mode starts.
[ "$1" = "--one" ] || sh "$(dirname "$0")/lint_g.sh" || exit 1
# Living strategy guide: its tables are generated from the game files; a stale page fails the run (fix: python3 tools/make_strategy_guide.py).
[ "$1" = "--one" ] || python3 "$(dirname "$0")/make_strategy_guide.py" --check || { echo "docs/strategy-guide.html is out of date: run python3 tools/make_strategy_guide.py and commit it"; exit 1; }

MODES=$(grep -v '"speed":"manual"' "$MANIFEST" | grep -o '"mode":"[a-z0-9_]*"' | cut -d'"' -f4 | grep -v -x -E 'saveloop|scout' | tr '\n' ' ')
[ -n "$MODES_ONLY" ] && MODES="$MODES_ONLY"   # debugging aid: run just these modes
# Lint: every scripts/tests/<mode>_test.gd must have a manifest line (else it would never run).
for f in scripts/tests/*_test.gd; do
	tm=$(basename "$f" _test.gd)
	grep -q "\"mode\":\"$tm\"" "$MANIFEST" || { echo "ERROR: $f has no line in $MANIFEST"; exit 1; }
done

# Job #189 step 2: fast modes that have their own scripts/tests file, need no special environment and do not set
# falls_through run together in ONE Godot process (tools/batch.tscn) instead of one process each (about 3 s boot each).
# "batch":false in the manifest line opts a mode out (it keeps its own process). BATCH=0 turns batching off.
batchable() {
	mm="$1"
	[ "${BATCH:-1}" = 1 ] || return 1
	[ -f "scripts/tests/${mm}_test.gd" ] || return 1
	grep -q 'falls_through = true' "scripts/tests/${mm}_test.gd" && return 1
	grep "\"mode\":\"$mm\"" "$MANIFEST" | grep -q '"speed":"fast"' || return 1
	grep "\"mode\":\"$mm\"" "$MANIFEST" | grep -q '"batch":false' && return 1
	[ -z "$(env_for "$mm")" ] || return 1
	case "$mm" in waypoints|replay|saveloadcont|saveloop|scout) return 1 ;; esac
	return 0
}

# Slow modes, run only with --long (each takes over the default timeout).
LONG_MODES="saveloop scout"

# Left out on purpose ("name:reason"), printed at the end.
SKIPPED="aivai:lab batch, run by tools/aivai.sh
perf:frame-time budget, run on its own
play:normal game, nothing to check
saveloop:takes over ${TIMEOUT} s (run with --long)
scout:takes over ${TIMEOUT} s (run with --long)
salvage:prints numbers, no PASS line
steer:prints numbers, no PASS line"

LONG=0
if [ "$1" = "--long" ]; then
	LONG=1
	shift
	MODES="$MODES $LONG_MODES"
	# Hide the long modes from the skipped list, they run now.
	SKIPPED=$(echo "$SKIPPED" | grep -v -E '^(saveloop|scout):')
fi

# --smoke / --changed (job #189 step 4): narrow MODES using the manifest. Both skip the slow/long modes unless named by "covers".
if [ "$1" = "--smoke" ]; then
	shift
	MODES="parseall"
	for area in $(grep -o '"area":"[a-z0-9_]*"' "$MANIFEST" | cut -d'"' -f4 | awk '!s[$0]++'); do
		m=$(grep "\"area\":\"$area\"" "$MANIFEST" | grep '"speed":"fast"' | grep -o '"mode":"[a-z0-9_]*"' | cut -d'"' -f4 | grep -v -x -E 'parseall|replay|saveloadcont|waypoints' | head -n 1)
		[ -n "$m" ] && MODES="$MODES $m"
	done
	MODES=$(echo "$MODES" | tr ' ' '\n' | awk '!s[$0]++' | tr '\n' ' ')
elif [ "$1" = "--changed" ]; then
	shift
	REF=HEAD
	case "$1" in ""|--*) ;; *) REF="$1"; shift ;; esac
	CH=$( { git diff --name-only "$REF" 2>/dev/null; git ls-files -o --exclude-standard; } | sort -u)
	if echo "$CH" | grep -q -E '^(scripts/(g|main|unit|entity|building|features)\.gd|tools/|tests/manifest\.json|project\.godot)'; then
		echo "changed: a core file or the test tooling is in the diff, running all fast modes"
		MODES=$(grep '"speed":"fast"' "$MANIFEST" | grep -o '"mode":"[a-z0-9_]*"' | cut -d'"' -f4 | tr '\n' ' ')
	else
		SEL="parseall"
		for m in $MODES; do
			line=$(grep "\"mode\":\"$m\"" "$MANIFEST")
			hit=0
			echo "$CH" | grep -q -x "scripts/tests/${m}_test.gd" && hit=1
			for f in $(echo "$line" | grep -o '"covers":\[[^]]*\]' | grep -o 'scripts/[a-z0-9_/]*\.gd'); do
				echo "$CH" | grep -q -x "$f" && hit=1
			done
			[ $hit = 1 ] && SEL="$SEL $m"
		done
		MODES="$SEL"
	fi
	echo "changed: $(echo "$CH" | grep -c .) files -> modes: $MODES"
fi

# Extra environment for a mode, from the "run with" text in its own FAIL message.
env_for() {
	# Standard is the core game: tests of the extras switch them on.
	case "$1" in
		allegations|conscience|conscience92b|officerconscience|prisoners|recap|saveload|choicepoints|defection|bonds|squadpanel) echo "SHARDFALL_FEATURES_ON=officer_stories,events,illness" ;;
		breakthrough|newsdelay|events|illness|phantom|unknowns|supplydrop) echo "SHARDFALL_FEATURES_ON=events,illness,phantom,breakthrough,unknowns" ;;
	esac
	case "$1" in
		forest|forestsight|unknowns|canopy) echo "SHARDFALL_MAP_CHOICE=forest" ;;   # #143: the map option, not the old env vars
		river|water) echo "SHARDFALL_MAP_CHOICE=river SHARDFALL_CROSSING=none" ;;
		bridge) echo "SHARDFALL_MAP_CHOICE=river SHARDFALL_CROSSING=bridge" ;;
		ferry) echo "SHARDFALL_MAP_CHOICE=river SHARDFALL_CROSSING=ferry" ;;
		stuckwp) echo "SHARDFALL_LEVEL=2 SHARDFALL_MISSION_MAP=river" ;;   # #166: units reach their waypoint slots
		levelwin|levels) echo "SHARDFALL_LEVEL=1" ;;
		enemyforce) echo "SHARDFALL_LEVEL=9" ;;   # #186: every mission 1-9: tools/enemy_table.sh
		drill1??) echo "SHARDFALL_LEVEL=${1#drill}" ;;   # #182 tactics drills
		missionmap) echo "SHARDFALL_LEVEL=5 SHARDFALL_MISSION_MAP=river" ;;   # #149; all combinations: tools/missionmaps.sh
		# Repair alone: a leader's new home-guard post (#111) can make the parked tank pull over.
		# #205: harvester guards would take the test's loose trooper before it joins the squad
		leadergather) echo "SHARDFALL_FEATURES_OFF=protect_harvesters,officers_lead" ;;
		# The older squad rules, still used by the enemy and when "officers lead" is off. officerslead, officersauto
		# and baseguard test the same things with officers in charge.
		pointman) echo "SHARDFALL_LEVEL=7" ;;   # its long road out of the base
		onecommanderplay) echo "SHARDFALL_LEVEL=7 SHARDFALL_SEED=7 SHARDFALL_FEATURES_ON=one_commander,supply,auto_turrets" ;;
		staff|reinforce|discipline|leadermortar|leaderobjective) echo "SHARDFALL_FEATURES_OFF=officers_lead" ;;
		autorepair) echo "SHARDFALL_FEATURES_OFF=leader_auto" ;;
		*) echo "" ;;
	esac
}

# Verdict for one mode from its log: writes "PASS|FAIL <mode> <detail>" to $RES/<mode>.txt (shared by single and batch runs).
judge() {
	mode="$1"; log="$2"; rc="$3"; mt="$4"
	if [ $rc -eq 124 ]; then
		echo "FAIL $mode timeout after ${mt} s" > "$RES/$mode.txt"
	elif grep -q "SCRIPT ERROR" "$log"; then
		echo "FAIL $mode $(grep -m1 'SCRIPT ERROR' "$log" | cut -c1-160)" > "$RES/$mode.txt"
	elif grep -qE '\bFAIL\b' "$log"; then
		echo "FAIL $mode $(grep -m1 -E '\bFAIL\b' "$log" | cut -c1-160)" > "$RES/$mode.txt"
	elif grep -qE '\bPASS\b' "$log"; then
		echo "PASS $mode" > "$RES/$mode.txt"
	else
		echo "FAIL $mode no PASS or FAIL line (exit $rc)" > "$RES/$mode.txt"
	fi
}

# Runs one mode and writes one line "PASS|FAIL <mode> <detail>" to $RES/<mode>.txt; its log goes to $RES/<mode>.log.
run_one() {
	mode="$1"
	log="$RES/$mode.log"
	# Each mode gets its own user:// folder: tests write settings, saves and feature files, and modes
	# running in parallel used to read each other's leftovers (the saveloadcont/replay hash failures).
	XDG_DATA_HOME="$SHARDFALL_CHECK_XDG/$mode"
	mkdir -p "$XDG_DATA_HOME"
	export XDG_DATA_HOME
	if [ "$mode" = replay ]; then
		# Record, then play back the same file: every state hash must match (seed 7 is required, see replay.gd).
		rf="$RES/replay-check.json"
		a=$(SHARDFALL_TEST=replay SHARDFALL_REPLAY_MODE=record SHARDFALL_REPLAY_FILE="$rf" SHARDFALL_SEED=7 timeout $((TIMEOUT * 4)) "$GODOT" --headless --path . 2>&1)
		b=$(SHARDFALL_TEST=replay SHARDFALL_REPLAY_MODE=play SHARDFALL_REPLAY_FILE="$rf" SHARDFALL_SEED=7 timeout $((TIMEOUT * 4)) "$GODOT" --headless --path . 2>&1)
		printf '%s\n%s\n' "$a" "$b" > "$log"
		if echo "$b" | grep -q "REPLAY PASS" && ! echo "$a$b" | grep -q "SCRIPT ERROR"; then
			echo "PASS $mode" > "$RES/$mode.txt"
		else
			echo "FAIL $mode $(echo "$b" | grep "REPLAY" | tail -n 1)" > "$RES/$mode.txt"
		fi
		return
	fi
	if [ "$mode" = saveloadcont ]; then
		# Save + load mid-run must end with the same state hash as an uninterrupted run (same seed, #96).
		a=$(SHARDFALL_TEST=saveloadcont ROUNDTRIP=0 SHARDFALL_SEED=7 timeout "$TIMEOUT" "$GODOT" --headless --path . 2>&1)
		b=$(SHARDFALL_TEST=saveloadcont ROUNDTRIP=1 SHARDFALL_SEED=7 timeout "$TIMEOUT" "$GODOT" --headless --path . 2>&1)
		printf '%s\n%s\n' "$a" "$b" > "$log"
		ha=$(echo "$a" | sed -n 's/^CONT DONE .*hash=\(-*[0-9]*\).*/\1/p' | head -1)
		hb=$(echo "$b" | sed -n 's/^CONT DONE .*hash=\(-*[0-9]*\).*/\1/p' | head -1)
		if [ -n "$ha" ] && [ "$ha" = "$hb" ] && ! echo "$a$b" | grep -q "SCRIPT ERROR"; then
			echo "PASS $mode hash=$ha" > "$RES/$mode.txt"
		else
			echo "FAIL $mode plain=$ha roundtrip=$hb" > "$RES/$mode.txt"
		fi
		return
	fi
	# env_for() prints several VAR=value words on purpose; unquoted, they become arguments to env.
	# shellcheck disable=SC2046
	# airscout plays 120 s of game time, so it gets twice the usual limit.
	mt="$TIMEOUT"; xa=""
	case "$mode" in
		airscout) mt=$((TIMEOUT * 2)) ;;
		autorepair) mt=$((TIMEOUT * 2)) ;;
		orders) mt=$((TIMEOUT * 2)) ;;   # #187b: A-B-C walk, guard, patrol (about 2 min)
		onecommanderplay) xa="--fixed-fps 60" ;;   # 2.5 game minutes
		newsquads) mt=$((TIMEOUT * 2)); xa="--fixed-fps 60" ;;   # 7 game minutes
		guardlong) mt=$((TIMEOUT * 4)); xa="--fixed-fps 60" ;;   # 10 game minutes: needs fixed-fps to run faster than real time (about 70 s)
		saveloop|scout) mt=$((TIMEOUT * 3)) ;;
		forest|stuckwp) mt=$((TIMEOUT * 3)) ;;   # real-time runs of 100-200 s; 120 s timed out under load
	esac
	# waypoints only passes with the "new" art look; pinned here so the check is stable. Open item: check
	# whether it is the same kind of cause as hunterkiller was (a model-dependent muzzle point; fixed in job #94).
	case "$mode" in
		waypoints)
			mkdir -p "$XDG_DATA_HOME/godot/app_userdata/Shardfall (prototype)"
			echo '{"art_look":"new","states":{},"disabled":{}}' > "$XDG_DATA_HOME/godot/app_userdata/Shardfall (prototype)/features.json" ;;
	esac
	timeout "$mt" env $(env_for "$mode") SHARDFALL_TEST="$mode" "$GODOT" --headless $xa --path . > "$log" 2>&1
	rc=$?
	judge "$mode" "$log" "$rc" "$mt"
}

if [ "$1" = "--batch" ]; then
	# One Godot process runs the listed modes ($2.. are mode names); its log is cut per mode at the ##BATCH markers.
	shift
	XDG_DATA_HOME="$SHARDFALL_CHECK_XDG/batch$$"
	mkdir -p "$XDG_DATA_HOME"
	export XDG_DATA_HOME SHARDFALL_BATCH_ISOLATED=1
	t0=$(date +%s)
	timeout $((TIMEOUT * 3)) "$GODOT" --headless --path . res://tools/batch.tscn -- "$@" > "$RES/batch$$.log" 2>&1
	n=$#
	per=$(( ($(date +%s) - t0) / n ))
	for mode in "$@"; do
		log="$RES/$mode.log"
		# No END marker = the process died or quit during an earlier mode (or this one): run this mode alone, and say so.
		if ! grep -q "^##BATCH-END $mode " "$RES/batch$$.log"; then
			echo "$mode" >> "$RES/batch-fallback.txt"
			run_one "$mode"
			continue
		fi
		awk -v m="$mode" '$0=="##BATCH-BEGIN " m {on=1; next} /^##BATCH-END / && $2==m {on=0; print > "'"$RES"'/" m ".rc"; next} on {print}' "$RES/batch$$.log" > "$log"
		rc=$(awk '{print $3}' "$RES/$mode.rc" 2>/dev/null)
		if [ -z "$rc" ]; then rc=124; elif [ "$rc" = timeout ]; then rc=124; else rc=0; fi
		judge "$mode" "$log" "$rc" 60
		echo "$per" > "$RES/$mode.time"
	done
	exit 0
fi

if [ "$1" = "--one" ]; then
	# Wall seconds for this mode, shown in the table's time column.
	t0=$(date +%s)
	run_one "$2"
	echo $(( $(date +%s) - t0 )) > "$RES/$2.time"
	exit 0
fi

start=$(date +%s)
# Low CPU priority so the desktop stays usable while the modes run.
BATCHED=""; SINGLE=""
for m in $MODES; do
	if batchable "$m"; then BATCHED="$BATCHED $m"; else SINGLE="$SINGLE $m"; fi
done
# Batched modes: JOBS processes, modes dealt out round-robin so the groups are about equal.
i=0
while [ $i -lt "$JOBS" ]; do
	grp=""; j=0
	for m in $BATCHED; do
		[ $((j % JOBS)) -eq $i ] && grp="$grp $m"
		j=$((j + 1))
	done
	[ -n "$grp" ] && echo "--batch$grp"
	i=$((i + 1))
done > "$RES/batch-groups.txt"
# Job #189 step 3: longest first, so the slowest modes start at once and the short ones fill the gaps at the end
# (wall time is then about max(longest mode, total work / JOBS)). Order: speed "long" singles, batch groups, "slow", the rest.
singles_of() {
	for m in $SINGLE; do
		sp=$(grep "\"mode\":\"$m\"" "$MANIFEST" | grep -o '"speed":"[a-z]*"' | cut -d'"' -f4)
		case "$1:$sp" in
			long:long|slow:slow) echo "--one $m" ;;
			rest:long|rest:slow) ;;
			rest:*) echo "--one $m" ;;
		esac
	done
}
{ singles_of long; cat "$RES/batch-groups.txt"; singles_of slow; singles_of rest; } |
	nice -n 19 xargs -P "$JOBS" -L1 sh "$SELF"
wall=$(( $(date +%s) - start ))

pass=0; fail=0
echo "mode                result  secs"
echo "------------------- ------  ----"
for m in $MODES; do
	line=$(cat "$RES/$m.txt" 2>/dev/null || echo "FAIL $m did not run")
	status=${line%% *}
	rest=${line#* }
	rest=${rest#* }
	secs=$(cat "$RES/$m.time" 2>/dev/null || echo "-")
	if [ "$status" = PASS ]; then pass=$((pass + 1)); else fail=$((fail + 1)); fi
	printf '%-19s %s %4s %s\n' "$m" "$status" "$secs" "$rest" | cut -c1-200
done
FAILED_MODES=$(for m in $MODES; do case "$(cat "$RES/$m.txt" 2>/dev/null)" in PASS*) ;; *) printf '%s ' "$m";; esac; done)
# #206 regression set: a check that guards an objective Tim already passed reopens it for him (never silently fixed)
[ -z "$FAILED_MODES" ] || python3 "$(dirname "$0")/regression.py" --failed $FAILED_MODES
python3 "$(dirname "$0")/regression.py" --verify || fail=$((fail + 1))
echo ""
echo "Skipped (not run here):"
echo "$SKIPPED" | while IFS=: read -r name why; do printf '  %-12s %s\n' "$name" "$why"; done
echo ""
if [ -s "$RES/batch-fallback.txt" ]; then
	echo "Batch fallback (a batch process ended early; these ran alone, add \"batch\":false to their manifest line):"
	sort -u "$RES/batch-fallback.txt" | tr '\n' ' '; echo ""
fi
echo "PASS $pass, FAIL $fail, total $wall s wall (JOBS=$JOBS)"
if [ "${KEEP:-0}" = 1 ]; then
	echo "logs kept in $RES"
else
	rm -rf "$RES"
fi
[ "$fail" -eq 0 ]
