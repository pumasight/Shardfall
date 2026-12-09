# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=levels. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const LevelsScript = preload("res://scripts/levels.gd")

## SHARDFALL_LEVEL=<id> SHARDFALL_TEST=levels: every level in the data is well formed, and the chosen level
## spawned exactly its start buildings, units and money. Win/lose checks are not covered yet.
func tick(_delta: float) -> void:
	var problems: Array = []
	for id in LevelsScript.ids():
		var lv: Dictionary = LevelsScript.get_level(id)
		if lv.get("id", -1) != id or lv.get("hints", []).size() != 3 or not lv.has("win") or not lv.has("lose"):
			problems.append("level %d malformed" % id)
	if not LevelsScript.get_level(99).is_empty():
		problems.append("unknown id returned data")
	if main.level.is_empty():
		problems.append("no level loaded (set SHARDFALL_LEVEL)")
	else:
		for team in 2:
			var want_b := 0
			var want_u := 0
			for b in main.level.start.buildings:
				if b[1] == team:
					want_b += 1
			for u in main.level.start.units:
				if u[1] == team:
					want_u += 1
			var got_b: int = G.buildings.filter(func(bld): return bld.team == team and bld.kind != "bridge").size()
			var got_u: int = G.units.filter(func(unit): return unit.team == team).size()
			if got_b != want_b:
				problems.append("team %d buildings %d/%d" % [team, got_b, want_b])
			if got_u != want_u:
				problems.append("team %d units %d/%d" % [team, got_u, want_u])
		if G.money[0] != main.level.money[0] or G.money[1] != main.level.money[1]:
			problems.append("money %s" % str(G.money))
	var ok := problems.is_empty()
	print("LEVELS %s level=%s problems=%s" % ["PASS" if ok else "FAIL", str(main.level.get("id", "none")), str(problems)])
	main.get_tree().quit()
