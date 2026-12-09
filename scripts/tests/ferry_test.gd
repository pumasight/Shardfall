# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=ferry. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=ferry (change #48 step 4): no land route across the river, yet a trooper
## boards the raft at one bank, is carried over and reaches its goal on the far bank.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		if G.ferries.is_empty():
			print("FERRY FAIL: run with SHARDFALL_MAP=forest SHARDFALL_RIVER=1 SHARDFALL_FERRY=1")
			main.get_tree().quit()
			return
		var f = G.ferries[0]
		var problems: Array = []
		if G.has_route(f.docks[0], f.docks[1]):
			problems.append("land route across the river exists")
		var t = main.spawn_unit("trooper", G.PLAYER, f.docks[0])
		t.hp = 9999.0  # only the crossing is under test
		t.cmd_move(f.docks[1])
		if t.ferry_goal == null:
			problems.append("no ferry order (ferry_goal null)")
		main._scn = {"t": t, "goal": f.docks[1], "problems": problems, "t0": G.time, "rode": false}
		return
	var t = main._scn["t"]
	var alive: bool = is_instance_valid(t) and t.alive
	if alive and t.riding != null:
		main._scn["rode"] = true
	var done: bool = alive and t.riding == null and main._scn["rode"] and t.position.distance_to(main._scn["goal"]) < 3.0
	if not done and alive and G.time - main._scn["t0"] < 120.0:
		return
	var problems: Array = main._scn["problems"]
	if not main._scn["rode"]:
		problems.append("trooper never boarded")
	if not done:
		problems.append("trooper did not land at the goal (alive=%s)" % alive)
	print("FERRY %s %s (%.0f s)" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems), G.time - main._scn["t0"]])
	main.get_tree().quit()
