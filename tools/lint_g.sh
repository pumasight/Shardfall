#!/bin/sh
# Shardfall - GPL-3.0-or-later
# Coupling ratchet: counts raw `G.units` / `G.buildings` reaches per script and fails if a file's count
# rose (or a new file has any) compared with tools/lint_g.baseline. Counts may only go down.
#   tools/lint_g.sh            check
#   tools/lint_g.sh --update   rewrite the baseline (only after a count FELL, never to hide a rise)
# New code should use accessors (G.units_near_into, G.squads_for(team), ...) instead of raw arrays.
cd "$(dirname "$0")/.." || exit 1
BASE=tools/lint_g.baseline
NOW=$(mktemp)
git ls-files 'scripts/*.gd' | while read -r f; do
	n=$(grep -cE '\bG\.(units|buildings)\b' "$f")
	[ "$n" -gt 0 ] && echo "$f $n"
done | sort > "$NOW"
if [ "$1" = "--update" ]; then cp "$NOW" "$BASE"; rm -f "$NOW"; echo "baseline updated"; exit 0; fi
awk 'NR==FNR{b[$1]=$2; next} { if (!($1 in b) || $2 > b[$1]) { printf "RISE %s: %d (baseline %d)\n", $1, $2, ($1 in b)?b[$1]:0; bad=1 } }
     END{ if (bad) exit 1 }' "$BASE" "$NOW"
rc=$?
tot=$(awk '{s+=$2} END{print s+0}' "$NOW")
rm -f "$NOW"
if [ $rc -eq 0 ]; then echo "lint_g OK: $tot raw reaches"; else echo "lint_g FAIL: raw G.units/G.buildings reaches rose; use an accessor"; fi
exit $rc
