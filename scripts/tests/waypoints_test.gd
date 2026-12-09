# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=waypoints. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=waypoints: queue three legs (move, shift-move, shift-attack-move) and check the unit
## starts them in order (its goal changes to each point in turn) and ends idle at the last one.
func tick(_delta: float) -> void:
	if main._wp.is_empty():
		for u in G.units:
			if u.team == G.PLAYER:
				u.cmd_stop()
		var t = main.spawn_unit("tank", G.PLAYER, Vector3(18.0, 0.0, 153.0))
		var pts := [Vector3(30.0, 0.0, 153.0), Vector3(52.0, 0.0, 153.0), Vector3(52.0, 0.0, 140.0)]
		t.cmd_move(pts[0])
		t.cmd_move(pts[1], true)
		t.cmd_amove(pts[2], true)
		main._wp = {"u": t, "pts": pts, "seen": [], "t0": main.test_t}
		print("WAYPOINTS queued=%d order=%s" % [t.waypoints.size() + 1, t.order])
		return
	var u = main._wp["u"]
	if not is_instance_valid(u) or not u.alive:
		print("WAYPOINTS FAIL unit died at t=%d seen=%d" % [int(main.test_t), main._wp["seen"].size()])
		main.get_tree().quit()
		return
	var seen: Array = main._wp["seen"]
	if seen.is_empty() or u.goal.distance_to(seen[seen.size() - 1]) > 0.01:
		seen.append(u.goal)
	var pts: Array = main._wp["pts"]
	if u.order == "idle" and u.waypoints.is_empty():
		var in_order := seen.size() == pts.size()
		for i in range(mini(seen.size(), pts.size())):
			in_order = in_order and seen[i].distance_to(pts[i]) < 0.01
		var at_end: bool = u.position.distance_to(pts[pts.size() - 1]) < 7.0   # amove stops a few metres short when the spot is taken
		var ok: bool = in_order and at_end
		print("WAYPOINTS %s legs_in_order=%s ended_at_last=%s pos=(%.1f,%.1f) t=%.1f" % ["PASS" if ok else "FAIL", in_order, at_end, u.position.x, u.position.z, main.test_t])
		main.get_tree().quit()
	elif main.test_t - main._wp["t0"] > 90.0:
		print("WAYPOINTS FAIL timeout seen=%d order=%s queue=%d pos=(%.1f,%.1f)" % [seen.size(), u.order, u.waypoints.size(), u.position.x, u.position.z])
		main.get_tree().quit()
