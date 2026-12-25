# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=rout: a routing man takes 50% more damage while running, and normal damage once he stands.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	var u = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	var hit := func() -> float:
		u.hp = u.max_hp
		u.take_damage(10.0, "", null)
		return u.max_hp - u.hp
	var normal: float = hit.call()
	u.routed = true
	u.moving = true
	var running: float = hit.call()
	u.moving = false
	var standing: float = hit.call()
	var ok := normal > 0.0 and absf(running - normal * 1.5) < 0.01 and absf(standing - normal) < 0.01
	print("rout: normal %.1f running %.1f standing %.1f" % [normal, running, standing])
	print("rout: PASS" if ok else "rout: FAIL")
	main.end_test()
