# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=waypoints71. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=waypoints71: the planned path lists the current goal plus each queued leg (what the
## overlay draws as numbered dots), and X (the same G.issue path) clears the queue but keeps the current leg.
func tick(_delta: float) -> void:
	for u in G.units:
		if u.team == G.PLAYER:
			u.cmd_stop()
	var t = main.spawn_unit("tank", G.PLAYER, Vector3(18.0, 0.0, 153.0))
	G.issue(G.PLAYER, {"type": "move", "units": [t], "pos": Vector3(30.0, 0.0, 153.0)})
	G.issue(G.PLAYER, {"type": "move", "units": [t], "pos": Vector3(52.0, 0.0, 153.0), "append": true})
	G.issue(G.PLAYER, {"type": "amove", "units": [t], "pos": Vector3(52.0, 0.0, 140.0), "append": true})
	var before: int = t.path_points().size()
	var queued_before: int = t.waypoints.size()
	var squad_before = t.squad
	G.issue(G.PLAYER, {"type": "clear_waypoints", "units": [t]})
	var after: int = t.path_points().size()
	var still_moving: bool = t.order == "move" or t.order == "amove"
	var ok: bool = before == 3 and queued_before == 2 and after == 1 and t.waypoints.is_empty() and still_moving and t.squad == squad_before
	print("WAYPOINTS71 %s points_before=%d points_after=%d queued_before=%d order=%s" % ["PASS" if ok else "FAIL", before, after, queued_before, t.order])
	main.get_tree().quit()
