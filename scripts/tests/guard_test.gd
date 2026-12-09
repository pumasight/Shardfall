# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=guard. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	for u in G.units:
		if u.team == G.PLAYER or u.team == G.ENEMY:
			u.cmd_stop()
	var h = main.spawn_unit("harvester", G.PLAYER, Vector3(18.0, 0.0, 170.0))
	var t = main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 170.0))
	G.rebuild_hash()
	h.start_harvest(null)
	var h0: Vector3 = h.position
	G.issue(G.PLAYER, {"type": "guard", "units": [t], "target": h})
	var max_d := 0.0
	var min_d := 1e9
	var moved := false
	var states := {}
	for i in 900:
		h._physics_process(0.1)
		t._physics_process(0.1)
		states[h.hstate] = true
		if h.position.distance_to(h0) > 3.0:
			moved = true
		if i > 150:
			max_d = maxf(max_d, t.position.distance_to(h.position))
			min_d = minf(min_d, t.position.distance_to(h.position))
	# Job change #115: after the guard has walked out (first 15 s), it keeps a standoff ring (about 10 m), never on the harvester (min 7 m).
	var stays: bool = moved and max_d <= 16.0 and min_d >= 7.0 and t.guard_of == h
	# The guarded harvester dies: the trooper drops the guard and goes idle.
	h.take_damage(9999.0, "", null)
	for i in 8:
		t._physics_process(0.1)
	var dropped: bool = t.guard_of == null and t.order == "idle"
	# Guard the HQ: an enemy trooper walks up to it and the guard kills it, then the guard returns to its post.
	var hq = null
	for b in G.buildings:
		if b.team == G.PLAYER and b.kind == "hq":
			hq = b
	var g2 = main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(6.0, 0.0, 0.0))
	G.rebuild_hash()
	G.issue(G.PLAYER, {"type": "guard", "units": [g2], "target": hq})
	var e = main.spawn_unit("trooper", G.ENEMY, hq.position + Vector3(12.0, 0.0, 0.0))
	G.rebuild_hash()
	e.visible = true   # the fog pass is not run in this headless loop; mark the enemy as seen by the player
	var killed := false
	for i in 1500:
		g2._physics_process(0.1)
		if not e.alive:
			killed = true
			break
	for i in 60:
		g2._physics_process(0.1)
	var post_ok: bool = g2.position.distance_to(hq.position) <= 10.0 and g2.guard_of == hq
	var ok: bool = stays and dropped and killed and post_ok
	print("GUARD %s follow_max=%.1f follow_min=%.1f moved=%s states=%s dropped=%s hq_guard_kill=%s back_at_post=%s" % [
		"PASS" if ok else "FAIL", max_d, min_d, moved, str(states.keys()), dropped, killed, post_ok])
	main.get_tree().quit()
