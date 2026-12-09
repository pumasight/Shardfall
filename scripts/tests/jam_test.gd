# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=jam. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=jam: two tanks nose to nose are ordered to swap places. Both must get there
## (the head-on jam breaker in unit.gd); before it, both waited for each other forever.
func tick(_delta: float) -> void:
	if main._jam.is_empty():
		for u in G.units:
			if u.team == G.PLAYER:
				u.cmd_stop()
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var pa: Vector3 = bp + Vector3(30.0, 0.0, 0.0)
		var pb: Vector3 = pa + Vector3(8.0, 0.0, 0.0)
		var a = main.spawn_unit("tank", G.PLAYER, pa)
		var b = main.spawn_unit("tank", G.PLAYER, pb)
		a.rotation.y = PI / 2.0
		b.rotation.y = -PI / 2.0
		a.cmd_move(pb + Vector3(6.0, 0.0, 0.0))
		b.cmd_move(pa - Vector3(6.0, 0.0, 0.0))
		main._jam = {"a": a, "b": b, "ga": pb + Vector3(6.0, 0.0, 0.0), "gb": pa - Vector3(6.0, 0.0, 0.0), "t0": main.test_t}
		return
	var a = main._jam["a"]
	var b = main._jam["b"]
	var da: float = a.position.distance_to(main._jam["ga"])
	var db: float = b.position.distance_to(main._jam["gb"])
	var done: bool = da < 5.0 and db < 5.0
	if done or main.test_t - main._jam["t0"] > 40.0:
		print("JAM %s a=%.1f b=%.1f m from goal after %.0f s" % ["PASS" if done else "FAIL", da, db, main.test_t - main._jam["t0"]])
		main.get_tree().quit()
