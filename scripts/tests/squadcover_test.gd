# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=squadcover. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=squadcover: a squad holds at (10,10) with a tank and a rocket trooper. An enemy trooper
## appears 12 m away. PASS if the rocket trooper is still alive and the tank sits between it and the enemy
## (or the enemy is already dead). Numbers are printed so a FAIL can be read.
func tick(_delta: float) -> void:
	var hold_p := Vector3(10.0, 0.0, 10.0)
	if main._sc.is_empty():
		G.squads[G.PLAYER] = []  # fresh squads: join_squad would otherwise add units to an old squad
		var tank = main.spawn_unit("tank", G.PLAYER, Vector3(10.0, 0.0, 10.0))
		var rocket = main.spawn_unit("rocket", G.PLAYER, Vector3(13.0, 0.0, 10.0))
		var sq = tank.squad
		sq.add(tank)
		sq.add(rocket)
		sq.hold(hold_p)
		var foe = main.spawn_unit("trooper", G.ENEMY, Vector3(24.0, 0.0, 10.0))
		main._sc = {"tank": tank, "rocket": rocket, "foe": foe, "t0": main.test_t, "sq": sq}
		return
	if main.test_t - main._sc["t0"] < 4.0:
		return
	var tank2 = main._sc["tank"]
	var rocket2 = main._sc["rocket"]
	var foe2 = main._sc["foe"]
	var foe_dead: bool = not is_instance_valid(foe2) or not foe2.alive
	var shielded: bool = is_instance_valid(rocket2) and rocket2.alive and is_instance_valid(tank2) and tank2.alive \
		and is_instance_valid(foe2) and rocket2._shields_line(foe2.position, tank2)
	var ok: bool = is_instance_valid(rocket2) and rocket2.alive and (shielded or foe_dead)
	var rd: float = rocket2.position.distance_to(foe2.position) if is_instance_valid(rocket2) and is_instance_valid(foe2) else -1.0
	print("SQUADCOVER %s shielded=%s foe_dead=%s rocket_dist_to_foe=%.1f" % ["PASS" if ok else "FAIL", str(shielded), str(foe_dead), rd])
	if is_instance_valid(tank2) and is_instance_valid(rocket2):
		print("SQUADCOVER_DBG cover_orders=%d tank=%s/%s rocket=%s/%s foe=%s" % [main._sc["sq"].cover_orders, str(tank2.position), tank2.order, str(rocket2.position), rocket2.order, str(foe2.position) if is_instance_valid(foe2) else "gone"])
	main.get_tree().quit()
