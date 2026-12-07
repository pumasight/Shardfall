#!/usr/bin/env bash
# Balance lab (#178): scripted player vs each mission. Usage: tools/mission_batch.sh OUT.tsv "levels" "seeds" "difficulties"
# Env JOBS (default 4). Writes one MISSION line per run.
OUT="$1"; LEVELS="$2"; SEEDS="$3"; DIFFS="${4:-1}"
P="$(cd "$(dirname "$0")/.." && pwd)"
: > "$OUT"
for L in $LEVELS; do for D in $DIFFS; do for S in $SEEDS; do echo "$L $D $S"; done; done; done | \
xargs -P "${JOBS:-4}" -L1 bash -c 'SHARDFALL_LEVEL=$0 SHARDFALL_DIFFICULTY=$1 SEED=$2 SHARDFALL_SEED=$2 SHARDFALL_TEST=mission MAX_TIME=${MAX_TIME:-1500} timeout 900 godot --headless --path '"$P"' --fixed-fps 60 2>&1 | grep "^MISSION" >> '"$OUT"
sort -o "$OUT" "$OUT"
