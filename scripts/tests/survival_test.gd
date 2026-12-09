# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=survival. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=survival: a hurt trooper (under 35% HP, just hit, no order) walks back toward its base;
## a trooper on hold ground (G) stays where it is.
func tick(_delta: float) -> void:
	if main._sur.is_empty():
		for u in G.units:
			if u.team == G.PLAYER:
				u.cmd_stop()
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var t = main.spawn_unit("trooper", G.PLAYER, bp + Vector3(22.0, 0.0, 0.0))
		var t2 = main.spawn_unit("trooper", G.PLAYER, bp + Vector3(22.0, 0.0, 3.0))
		var e = main.spawn_unit("tank", G.ENEMY, bp + Vector3(90.0, 0.0, 0.0))
		t2.hold_ground = true
		for u in [t, t2]:
			u.hp = u.max_hp * 0.2
			u.take_damage(0.001, "", e)
		main._sur = {"t": t, "t2": t2, "base": base, "t0": main.test_t, "p2": t2.position,
			"d0": t.position.distance_to(base.position) if base != null else 0.0, "seen": false, "seen2": false}
		print("SURVIVAL hurt hp=%.1f base=%s" % [t.hp, base != null])
		return
	var t = main._sur["t"]
	var t2 = main._sur["t2"]
	if not is_instance_valid(t) or not t.alive or not is_instance_valid(t2) or not t2.alive:
		print("SURVIVAL FAIL unit died")
		main.get_tree().quit()
		return
	main._sur["seen"] = main._sur["seen"] or t.retreating
	main._sur["seen2"] = main._sur["seen2"] or t2.retreating
	if main.test_t - main._sur["t0"] < 1.5:
		return
	var base = main._sur["base"]
	var closer: bool = base != null and t.position.distance_to(base.position) < main._sur["d0"] - 2.0
	var retreat_ok: bool = main._sur["seen"] and closer
	var hold_ok: bool = not main._sur["seen2"] and t2.order != "move"
	var ok: bool = retreat_ok and hold_ok
	print("SURVIVAL %s retreat=%s hold_stays=%s | t: order=%s hp=%.1f hurt_t=%.2f retreating=%s pos=(%.1f,%.1f) goal=(%.1f,%.1f) | t2: order=%s pos=(%.1f,%.1f)" % ["PASS" if ok else "FAIL", retreat_ok, hold_ok, t.order, t.hp, t.hurt_t, t.retreating, t.position.x, t.position.z, t.goal.x, t.goal.z, t2.order, t2.position.x, t2.position.z])
	main.get_tree().quit()
