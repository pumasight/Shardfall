# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=command. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=command: a player order given to an enemy unit is ignored (team guard in G.issue).
func tick(_delta: float) -> void:
	if main._cmd.is_empty():
		var e = main.spawn_unit("trooper", G.ENEMY, Vector3(40.0, 0.0, 153.0))
		e.cmd_stop()
		main._cmd = {"e": e, "before": e.goal, "t0": main.test_t}
		G.issue(G.PLAYER, {"type": "move", "units": [e], "pos": Vector3(60.0, 0.0, 153.0)})
		return
	if main.test_t - main._cmd["t0"] < 1.0:
		return
	var e = main._cmd["e"]
	var ok: bool = is_instance_valid(e) and e.order == "idle" and e.goal.distance_to(main._cmd["before"]) < 0.01
	print("COMMAND %s enemy_order=%s goal=(%.1f,%.1f)" % ["PASS" if ok else "FAIL", e.order, e.goal.x, e.goal.z])
	main.get_tree().quit()
