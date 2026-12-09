# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=hitarc. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var c := Vector3(18.0, 0.0, 120.0)
	for u in G.units.duplicate():
		u.queue_free()
		G.units.erase(u)
	var tr = main.spawn_unit("trooper", G.PLAYER, c)
	tr.selected = true
	var seen = main.spawn_unit("trooper", G.ENEMY, c + Vector3(0.0, 0.0, 8.0))   # south: bearing +90 deg
	var mo = main.spawn_unit("mortar", G.ENEMY, c + Vector3(-60.0, 0.0, 0.0))    # far west, unseen: bearing 180 deg
	G.rebuild_hash()
	G.hitarcs.clear()
	tr.take_damage(3.0, "bullet", seen)
	var made: bool = G.hitarcs.size() == 1
	var ang_ok: bool = made and absf(angle_difference(G.hitarcs[0]["ang"], Vector2(seen.position.x - tr.position.x, seen.position.z - tr.position.z).angle())) < 0.001
	tr.take_damage(3.0, "bullet", seen)
	var merged: bool = G.hitarcs.size() == 1 and G.hitarcs[0]["power"] > 5.9
	var pts: PackedVector3Array = G.HitArc.chevron(G.hitarcs[0], tr.position, tr.radius, 1.0)
	var tip_ok: bool = pts[1].z > tr.position.z and pts[0].z > pts[1].z and pts[2].z > pts[1].z   # V opens away from the victim
	G.time += G.HitArc.MERGE_T + 0.1
	tr.take_damage(3.0, "bullet", seen)
	var again: bool = G.hitarcs.size() == 2
	G.hitarcs.clear()
	var blur_ok := true
	var exact := 0
	for i in 20:
		tr.take_damage(1.0, "mortar", mo)
		var d: float = absf(angle_difference(G.hitarcs[0]["ang"], Vector2(mo.position.x - tr.position.x, mo.position.z - tr.position.z).angle()))
		blur_ok = blur_ok and d <= G.HitArc.BLUR + 0.001
		if d < 0.0001:
			exact += 1
		G.hitarcs.clear()
	var blurred: bool = exact < 20
	tr.take_damage(3.0, "bullet", seen)
	G.time += G.HitArc.EDGE_LIFE + 0.5
	G.HitArc.tick()
	var faded: bool = G.hitarcs.is_empty()
	var cyc_ok: bool = G.HitArc.next_size_name("small") == "normal" and G.HitArc.next_size_name("normal") == "big" and G.HitArc.next_size_name("big") == "small"
	# Off-screen wedge: victim left / right / above / below a 1000x600 view.
	var vp := Vector2(1000.0, 600.0)
	var dirs := {Vector2(-300.0, 300.0): PI, Vector2(1300.0, 300.0): 0.0, Vector2(500.0, -400.0): -PI * 0.5, Vector2(500.0, 900.0): PI * 0.5}
	var edge_ok := true
	for sp in dirs:
		var on: bool = G.HitArc.off_screen(sp, vp)
		var ep: Vector2 = G.HitArc.edge_point(sp, vp)
		var inside: bool = Rect2(Vector2.ZERO, vp).has_point(ep)
		edge_ok = edge_ok and on and inside and absf(angle_difference((ep - vp * 0.5).angle(), dirs[sp])) < 0.001
	edge_ok = edge_ok and not G.HitArc.off_screen(vp * 0.5, vp)
	# Switch off: nothing is created.
	G.Features.snapshot()
	G.Features._snap["states"]["hit_arcs"] = "off"
	tr.take_damage(3.0, "bullet", seen)
	var off_none: bool = G.hitarcs.is_empty()
	G.Features._snap["states"].erase("hit_arcs")
	var ok: bool = made and ang_ok and merged and tip_ok and again and blur_ok and blurred and faded and edge_ok and off_none and cyc_ok
	print("HITARC %s made=%s angle=%s merged=%s v_shape=%s new_after_gap=%s blur_within=%s blurred=%s faded=%s edge_wedge=%s off_switch=%s size_cycle=%s" % [
		"PASS" if ok else "FAIL", made, ang_ok, merged, tip_ok, again, blur_ok, blurred, faded, edge_ok, off_none, cyc_ok])
	main.get_tree().quit()
