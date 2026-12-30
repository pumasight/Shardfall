#!/bin/sh
# The one-commander trial (docs/design/ONE-COMMANDER.md) with the supply bar and automatic turrets on. Pick any level from 5 up, or Skirmish.
# The normal game is unchanged; the same switches are in F4.
export SHARDFALL_FEATURES_ON=one_commander,supply,auto_turrets
exec "${GODOT:-$HOME/.local/bin/godot}" --path "$(cd "$(dirname "$0")/.." && pwd)"
