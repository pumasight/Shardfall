# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=bomber. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=bomber (change #42): (1) with 3 bombers alive a 4th cannot be trained; (2) one bomber 3 m from
## a clump of 3 enemy troopers (with a friendly trooper beside them) runs in and blows up: 2+ troopers die, the
## friendly takes damage, the bomber is dead.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var parked := []
		for i in 3:
			parked.append(main.spawn_unit("bomber", G.PLAYER, bp + Vector3(20.0 + 3.0 * i, 0.0, 12.0)))
		var capped: bool = not G.can_train(G.PLAYER, "bomber")
		for u in parked:
			G.units.erase(u)
			u.queue_free()
		var c: Vector3 = bp + Vector3(24.0, 0.0, -10.0)
		var es := []
		for off in [Vector3(0, 0, 0), Vector3(1.0, 0, 0), Vector3(0, 0, 1.0)]:
			es.append(main.spawn_unit("trooper", G.ENEMY, c + off))
		var f = main.spawn_unit("trooper", G.PLAYER, c + Vector3(1.5, 0.0, 2.5))
		var b = main.spawn_unit("bomber", G.PLAYER, c + Vector3(-3.0, 0.0, 0.0))
		main._scn = {"capped": capped, "es": es, "f": f, "b": b, "t0": G.time}
		print("BOMBER start capped_at_3=%s" % capped)
		return
	var b = main._scn["b"]
	var f = main._scn["f"]
	var es: Array = main._scn["es"]
	var dead := 0
	for e in es:
		if not is_instance_valid(e) or not e.alive:
			dead += 1
	var blown: bool = not is_instance_valid(b) or not b.alive
	if not blown and G.time - main._scn["t0"] < 15.0:
		return
	# A friendly that is hurt OR killed by the blast counts as hit.
	var friend_hit: bool = not is_instance_valid(f) or not f.alive or f.hp < f.max_hp
	var ok: bool = main._scn["capped"] and blown and dead >= 2 and friend_hit
	var fhp: float = f.hp if is_instance_valid(f) else 0.0
	print("BOMBER %s capped=%s blown=%s troopers_dead=%d/3 friend_hp=%.0f friend_hit=%s" % ["PASS" if ok else "FAIL", main._scn["capped"], blown, dead, fhp, friend_hit])
	main.get_tree().quit()
