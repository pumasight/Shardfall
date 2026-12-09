# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=squadattack. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## K-style squad attack-move: the spawned troopers should walk most of the way to the clicked point.
## (The squad can absorb other player units nearby, so only the spawned ones are measured.)
func tick(_delta: float) -> void:
	var goal := Vector3(30.0, 0.0, 10.0)
	if main._sa.is_empty():
		var us: Array = []
		for i in 3:
			us.append(main.spawn_unit("trooper", G.PLAYER, Vector3(10.0 + i, 0.0, 10.0)))
		var sq = us[0].squad
		if sq == null:
			print("SQUADATTACK FAIL no squad")
			main.get_tree().quit()
			return
		for u in us:
			sq.add(u)   # make sure all three are in the squad that gets the order
		sq.attack(goal)
		main._sa = {"us": us, "t0": main.test_t, "d0": main._sa_dist(us, goal)}
		return
	if main.test_t - main._sa["t0"] < 25.0:
		return
	var list: Array = main._sa["us"].filter(func(u): return is_instance_valid(u) and u.alive)
	var d1 := main._sa_dist(list, goal)
	var d0: float = main._sa["d0"]
	print("SQUADATTACK %s dist_start=%.1f dist_end=%.1f alive=%d" % ["PASS" if d1 < d0 - 8.0 else "FAIL", d0, d1, list.size()])
	main.get_tree().quit()
