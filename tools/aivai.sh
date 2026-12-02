#!/usr/bin/env bash
# Shardfall AI-vs-AI lab (Job change #32). Runs one headless game per seed, no player input.
# Usage: tools/aivai.sh OUT_DIR "1 2 3" [AI_A] [AI_B]
# Env: JOBS (games at once, default 2; use 6 on a 12-core box), GAME_TIMEOUT (wall seconds per game, default 1500), MAX_TIME (game seconds, default 900).
#      ORIENT (label for the side layout, default "normal"), FORCE=1 (rerun seeds already in the results TSV).
#      LAB_TSV (results cache, default results/lab.tsv in the game folder).
# Writes OUT_DIR/<game>_timeline.tsv, <game>_summary.tsv, seed_<n>.log and all_summary.tsv.
# Cache (#80): every finished game is appended to LAB_TSV with its commit, setting, seed, orientation and flags.
# A seed already in LAB_TSV for the same commit + setting + orientation + flags is skipped (no game run).
set -euo pipefail
OUT="$1"
SEEDS="$2"
AI_A="${3:-10}"
AI_B="${4:-10}"
PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$OUT"

# Cache key parts. A dirty scripts/ or tools/ folder gets "+dirty" so uncommitted edits never reuse old results.
COMMIT="$(git -C "$PROJECT" rev-parse --short HEAD 2>/dev/null || echo nogit)"
if [[ -n "$(git -C "$PROJECT" status --porcelain -- scripts tools 2>/dev/null)" ]]; then COMMIT="$COMMIT+dirty"; fi
SETTING="A${AI_A}-${AI_A_TYPE:-none}_vs_B${AI_B}-${AI_B_TYPE:-none}"
ORIENT="${ORIENT:-normal}"
FLAGS="MAX_TIME=${MAX_TIME:-900} $(env | { grep '^SHARDFALL_AIVAI_' || true; } | sort | tr '\n' ' ')"
LAB_TSV="${LAB_TSV:-$PROJECT/results/lab.tsv}"
mkdir -p "$(dirname "$LAB_TSV")"
[[ -f "$LAB_TSV" ]] || printf 'date\tcommit\tsetting\tseed\torientation\twinner\tgame_s\tlosses\tdraws\tflags\n' > "$LAB_TSV"

# Prints the cached row for a seed (empty if none). Columns: 2=commit 3=setting 4=seed 5=orientation 10=flags.
cached_row() {
	awk -F'\t' -v c="$COMMIT" -v s="$SETTING" -v n="$1" -v o="$ORIENT" -v f="$FLAGS" \
		'NR>1 && $2==c && $3==s && $4==n && $5==o && $10==f {print; exit}' "$LAB_TSV"
}

run_one() {
	# SHARDFALL_SEED too: the event modules (weather, truce, illness, phantom, surprise...) read that
	# variable, not SEED. Without it they used randomize() and lab runs were not reproducible.
	SHARDFALL_TEST=aivai SEED="$1" SHARDFALL_SEED="$1" AI_A="$AI_A" AI_B="$AI_B" AIVAI_OUT="$OUT" \
		MAX_TIME="${MAX_TIME:-900}" timeout "${GAME_TIMEOUT:-1500}" godot --headless --path "$PROJECT" --fixed-fps 60 \
		> "$OUT/seed_$1.log" 2>&1
}

# Rolling pool: start the next seed as soon as one game finishes (seeds stay fixed per game,
# so results do not depend on finish order). Cached seeds are skipped here.
RUN_SEEDS=""
for s in $SEEDS; do
	if [[ "${FORCE:-0}" != 1 ]] && [[ -n "$(cached_row "$s")" ]]; then
		echo "cached: seed $s ($SETTING, $COMMIT) skipped"
		continue
	fi
	RUN_SEEDS="$RUN_SEEDS $s"
	while (( $(jobs -rp | wc -l) >= ${JOBS:-2} )); do wait -n || true; done
	run_one "$s" &
done
wait

# Append the games that ran to the cache. The game writes <name>_summary.tsv with the seed in the name.
for s in $RUN_SEEDS; do
	sf=$(ls "$OUT"/*_s"$s"_summary.tsv 2>/dev/null | head -n 1 || true)
	if [[ -z "$sf" ]]; then echo "warning: seed $s wrote no summary (see $OUT/seed_$s.log)" >&2; continue; fi
	# summary columns: 1 name 2 winner 3 game_s 4 first_loss_s 5 lost_a 6 lost_b
	IFS=$'\t' read -r _ winner game_s _ lost_a lost_b _ < <(tail -n 1 "$sf")
	draws=0; [[ "$winner" == draw ]] && draws=1
	printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s:%s\t%s\t%s\n' "$(date -I)" "$COMMIT" "$SETTING" "$s" "$ORIENT" \
		"$winner" "$game_s" "$lost_a" "$lost_b" "$draws" "$FLAGS" >> "$LAB_TSV"
done

# One line per game that ran this time (the glob skips all_summary.tsv itself; written to a temp file first).
TMP="$OUT/.all.tmp"
{ printf 'name\twinner\tgame_s\tfirst_loss_s\tlost_a\tlost_b\tbld_a\tbld_b\tgeneral_a\tgeneral_b\n'
  for f in "$OUT"/*_summary.tsv; do
    [[ -f "$f" && "$(basename "$f")" != all_summary.tsv ]] || continue
    tail -n +2 "$f"
  done; } > "$TMP"
mv "$TMP" "$OUT/all_summary.tsv"
echo "done: $(($(wc -l < "$OUT/all_summary.tsv") - 1)) games ran -> $OUT/all_summary.tsv"

# Draw-rate line over every seed of this batch, read from the cache (cached and new alike).
read -r n draws < <(for s in $SEEDS; do cached_row "$s"; done | awk -F'\t' '{n++; d+=$9} END {print n+0, d+0}')
if (( n > 0 )); then
	echo "draw rate: $draws/$n ($(awk -v d="$draws" -v n="$n" 'BEGIN {printf "%.0f", 100*d/n}')%) for $SETTING, commit $COMMIT"
fi
echo "cache: $LAB_TSV"
