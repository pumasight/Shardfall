#!/usr/bin/env bash
# Shardfall stability soak (#156 area 7): one AI-vs-AI game WITH rendering on a private Xvfb display.
# Fails on any ERROR/WARNING line (except the known Godot exit leak), memory growth, or frame spikes.
# Usage: tools/soak.sh [SEED] [GAME_SECONDS] [headless|render]   (defaults 1, 1200, headless)
# headless = fast, checks memory growth + frame spikes + errors. render = Xvfb with software GL (about 6x slower than real
# time, so use ~60 game seconds): checks only the errors/warnings from drawing the HUD and world; frame times are not meaningful there.
# Env: SOAK_TIMEOUT (wall seconds, default 2400), MEM_GROWTH_MB (default 40), SPIKE_MS (default 50), SPIKE_MAX (default 20)
cd "$(dirname "$0")/.." || exit 2
SEED="${1:-1}"; SECS="${2:-1200}"; MODE="${3:-headless}"
OUT="${SOAK_OUT:-/tmp/shardfall-soak}"; mkdir -p "$OUT"
LOG="$OUT/soak_${MODE}_$SEED.log"; TSV="$OUT/soak_${MODE}_$SEED.tsv"; rm -f "$LOG" "$TSV"
SHARDFALL_TEST=aivai SEED="$SEED" SHARDFALL_SEED="$SEED" AI_A=10 AI_B=10 AIVAI_OUT="$OUT" MAX_TIME="$SECS" SOAK_LOG="$TSV" \
	timeout "${SOAK_TIMEOUT:-2400}" $( [ "$MODE" = render ] && echo "tools/offscreen.sh godot --path . --resolution 1280x720" || echo "godot --headless --path ." ) --fixed-fps 60 > "$LOG" 2>&1
rc=$?
fail=0
# Known noise: leaked objects/resources printed at exit by Godot 4.7.2.
bad=$(grep -E "^(SCRIPT )?ERROR|^WARNING|^USER ERROR|^USER WARNING" "$LOG" | grep -viE "leaked|still in use|ObjectDB|resources? still|RID allocations|wd.xic|V-Sync mode, as changing" | sort | uniq -c | sort -rn | head -10)
[ -n "$bad" ] && { echo "FAIL errors/warnings:"; echo "$bad"; fail=1; }
[ "$rc" -eq 124 ] && { echo "FAIL timed out (wall clock)"; fail=1; }
if [ "$MODE" = render ]; then
	[ -s "$TSV" ] || { echo "FAIL no soak samples written"; fail=1; }
elif [ -s "$TSV" ]; then
	awk -F'\t' -v g="${MEM_GROWTH_MB:-40}" -v sp="${SPIKE_MS:-50}" -v sm="${SPIKE_MAX:-20}" '
		{ n++; t[n]=$1; m[n]=$2; o[n]=$3; nd[n]=$4; if ($5>sp) spikes++; if ($5>mx) mx=$5 }
		END { if (n<10) { print "FAIL too few samples: " n; exit 1 }
			a=int(n/3); b=n-a; ms=0; me=0; ns=0; ne=0
			for(i=1;i<=a;i++){ms+=m[i];ns+=nd[i]} for(i=b+1;i<=n;i++){me+=m[i];ne+=nd[i]}
			ms/=a; me/=a; ns/=a; ne/=a
			printf "samples %d, game %ss, mem %.0f->%.0f MB (first vs last third), nodes %.0f->%.0f, worst frame %.1f ms, frames>%dms: %d\n", n, t[n], ms, me, ns, ne, mx, sp, spikes+0
			bad=0; if (me-ms>g) {print "FAIL memory grew " me-ms " MB"; bad=1}
			if (spikes>sm) {print "FAIL frame spikes " spikes; bad=1}
			exit bad }' "$TSV" || fail=1
else
	echo "FAIL no soak samples written (game did not run?)"; fail=1
fi
grep -m1 -E "AIVAI|winner|draw" "$LOG" | cut -c1-200
[ $fail -eq 0 ] && echo "SOAK PASS seed $SEED" || echo "SOAK FAIL seed $SEED (log $LOG)"
exit $fail
