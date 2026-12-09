#!/usr/bin/env bash
# #186: the enemy's start force and its force after 300 game seconds, for every campaign mission. Usage: tools/enemy_table.sh [levels]
P="$(cd "$(dirname "$0")/.." && pwd)"
for L in ${@:-1 2 3 4 5 6 7 8 9}; do
	SHARDFALL_LEVEL=$L SHARDFALL_TEST=enemyforce timeout 400 ENEMYFORCE_SECONDS=300 godot --headless --path "$P" --fixed-fps 60 2>&1 | grep -E "^ENEMYFORCE"
done
