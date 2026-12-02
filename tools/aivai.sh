#!/usr/bin/env bash
# Shardfall AI-vs-AI lab (Job change #32). Runs one headless game per seed, no player input.
# Usage: tools/aivai.sh OUT_DIR "1 2 3" [AI_A] [AI_B]
# Env: JOBS (games at once, default 2; use 6 on a 12-core box), GAME_TIMEOUT (wall seconds per game, default 1500), MAX_TIME (game seconds, default 900).
# Writes OUT_DIR/<game>_timeline.tsv, <game>_summary.tsv, seed_<n>.log and all_summary.tsv.
set -euo pipefail
OUT="$1"
SEEDS="$2"
AI_A="${3:-10}"
AI_B="${4:-10}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$OUT"

run_one() {
	# SHARDFALL_SEED too: the event modules (weather, truce, illness, phantom, surprise...) read that
	# variable, not SEED. Without it they used randomize() and lab runs were not reproducible.
	SHARDFALL_TEST=aivai SEED="$1" SHARDFALL_SEED="$1" AI_A="$AI_A" AI_B="$AI_B" AIVAI_OUT="$OUT" \
		MAX_TIME="${MAX_TIME:-900}" timeout "${GAME_TIMEOUT:-1500}" godot --headless --path "$PROJECT" --fixed-fps 60 \
		> "$OUT/seed_$1.log" 2>&1
}

# Rolling pool: start the next seed as soon as one game finishes (seeds stay fixed per game,
# so results do not depend on finish order).
for s in $SEEDS; do
	while (( $(jobs -rp | wc -l) >= ${JOBS:-2} )); do wait -n || true; done
	run_one "$s" &
done
wait

# One line per game (the glob skips all_summary.tsv itself; written to a temp file first).
TMP="$OUT/.all.tmp"
{ printf 'name\twinner\tgame_s\tfirst_loss_s\tlost_a\tlost_b\tbld_a\tbld_b\tgeneral_a\tgeneral_b\n'
  for f in "$OUT"/*_summary.tsv; do
    [[ "$(basename "$f")" == all_summary.tsv ]] && continue
    tail -n +2 "$f"
  done; } > "$TMP"
mv "$TMP" "$OUT/all_summary.tsv"
echo "done: $(($(wc -l < "$OUT/all_summary.tsv") - 1)) games -> $OUT/all_summary.tsv"
