# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=highground. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=highground: the same trooper hit by the same shot from a flat cell and from a raised hill cell
## (level 2). The hill trooper must lose exactly HIGH_GROUND_DAMAGE (0.6) of the flat trooper's damage.
func tick(_delta: float) -> void:
	G.set_level(Vector2i(40, 40), Vector2i(6, 6), 2)  # hill: x 80..92 m, z 80..92 m
	var hill = main.spawn_unit("trooper", G.PLAYER, Vector3(85.0, 0.0, 85.0))
	var flat = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	# Real enemy troopers as the shooters (the damage code reads .alive on attackers). Quit in the same frame.
	var atk = main.spawn_unit("trooper", G.ENEMY, Vector3(78.0, 0.0, 85.0))  # just below the hill
	var shooter2 = main.spawn_unit("trooper", G.ENEMY, Vector3(28.0, 0.0, 20.0))  # same distance to the flat trooper
	# spawn_unit snaps to grid cell centres, which can move a unit ~1 m; the reach check needs exact spots.
	for pair in [[hill, Vector3(85.0, 0.0, 85.0)], [flat, Vector3(20.0, 0.0, 20.0)], [atk, Vector3(78.0, 0.0, 85.0)], [shooter2, Vector3(28.0, 0.0, 20.0)]]:
		pair[0].position = pair[1]
	var h0: float = hill.hp
	var f0: float = flat.hp
	hill.take_damage(20.0, "bullet", atk)
	flat.take_damage(20.0, "bullet", shooter2)
	var hill_loss: float = h0 - hill.hp
	var flat_loss: float = f0 - flat.hp
	var ratio: float = hill_loss / flat_loss if flat_loss > 0.0 else -1.0
	# Range: the hill trooper reaches a foe 13 m away (normal reach 11 m, x1.4 = 15.4 m on the hill); a flat one cannot.
	var far_hill = main.spawn_unit("trooper", G.ENEMY, Vector3(72.0, 0.0, 85.0))
	var far_flat = main.spawn_unit("trooper", G.ENEMY, Vector3(33.0, 0.0, 20.0))
	far_hill.position = Vector3(72.0, 0.0, 85.0)
	far_flat.position = Vector3(33.0, 0.0, 20.0)
	var hill_reach: bool = hill.in_reach(far_hill)
	var flat_reach: bool = flat.in_reach(far_flat)
	# Holding: an idle man on the hill drops a foe he cannot reach from there instead of walking down to him.
	far_hill.position = Vector3(20.0, 0.0, 24.0)   # flat ground (the map has its own hills, one near x 60)
	hill.order = "idle"
	hill.guard = hill.position
	hill.target = far_hill
	hill._do_idle(0.1)
	var holds: bool = hill.target == null and hill.position.distance_to(Vector3(85.0, 0.0, 85.0)) < 0.01
	var ok: bool = holds and G.level_at(hill.position) == 2 and G.level_at(atk.position) == 0 and absf(ratio - G.HIGH_GROUND_DAMAGE) < 0.01 \
		and hill_reach and not flat_reach
	print("HIGHGROUND %s hill_loss=%.2f flat_loss=%.2f ratio=%.3f expected=%.2f hill_reach_13m=%s flat_reach_13m=%s holds=%s" % ["PASS" if ok else "FAIL", hill_loss, flat_loss, ratio, G.HIGH_GROUND_DAMAGE, str(hill_reach), str(flat_reach), str(holds)])
	main.end_test()
