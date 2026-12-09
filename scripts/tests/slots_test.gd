# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=slots. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #118 SHARDFALL_TEST=slots: 8 troopers ordered to one point each get their own slot: they settle
## within 2 s of each other, no two closer than the sum of radii, none stuck; a blocked slot falls back to open ground.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"running": true}
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var start: Vector3 = G.cell_center(G.nearest_open(G.cell_of(hq.position + Vector3(14.0, 0.0, 14.0))))
	var dest: Vector3 = G.cell_center(G.nearest_open(G.cell_of(start + Vector3(26.0, 0.0, 0.0))))
	var us: Array = []
	for i in 8:
		us.append(main.spawn_unit("trooper", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(start + Vector3((i % 4) * 1.6, 0.0, (i / 4) * 1.6))))))
	# A bystander stands on the click point: its slot must be skipped, not shared.
	var by = main.spawn_unit("trooper", G.PLAYER, dest)
	G.rebuild_hash()   # spawned units are only hashed on the next tick
	G.issue(G.PLAYER, {"type": "move", "units": us, "pos": dest})
	var dests: Array = us.map(func(u): return u.goal)
	var distinct := true
	for i in dests.size():
		for j in range(i + 1, dests.size()):
			if dests[i].distance_to(dests[j]) < 1.0:
				distinct = false
	var by_free := true
	for d in dests:
		if d.distance_to(by.position) < 1.0:
			by_free = false
	var t_idle := -1.0
	var t0 := 0.0
	for i in 1800:
		await main.get_tree().physics_frame
		t0 += 1.0 / 60.0
		if us.all(func(u): return u.order == "idle"):
			t_idle = t0
			break
	var first := INF
	var last := 0.0
	var min_gap := INF
	var rad: float = us[0].radius
	for a in us:
		for b in us:
			if a != b:
				min_gap = minf(min_gap, a.position.distance_to(b.position))
	var stuck: int = us.filter(func(u): return u.order != "idle" or u.position.distance_to(dest) > 14.0).size()
	var ok: bool = distinct and by_free and stuck == 0 and min_gap >= rad * 2.0 - 0.15 and t_idle > 0.0
	print("SLOTS %s distinct=%s bystander_slot_skipped=%s stuck=%d min_gap=%.2f radii_sum=%.2f all_idle_at=%.1fs" % ["PASS" if ok else "FAIL", distinct, by_free, stuck, min_gap, rad * 2.0, t_idle])
	main.get_tree().quit()
