# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=leadergather. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #111 step 3 SHARDFALL_TEST=leadergather: with NO player input a squad leader first gathers the squad
## and a loose trooper nearby, then marches on its objective at one pace, and the pace is released when done.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"running": true}
	main._clear_squads()   # #181: also detaches the start units, whose company would otherwise own them
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position
	var toward := (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - base).normalized()
	var side := Vector3(-toward.z, 0.0, toward.x)
	for i in 3:   # spread out on purpose: they must gather first
		main.spawn_unit("trooper", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 12.0 + side * (i * 5.0)))))
	var loose = main.spawn_unit("trooper", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 14.0 - side * 8.0))))
	if loose.squad != null:
		loose.squad.remove(loose)
	var sq = G.squads[G.PLAYER][0]
	var size0: int = sq.living().size()
	var start: Vector3 = sq._centre()
	var saw_gather := false
	var saw_pace := false
	var gather_end := -1.0
	var gather_start := 0.0
	var t0: float = G.time
	while G.time - t0 < 60.0:
		await main.get_tree().physics_frame
		if sq.gathering:
			if not saw_gather:
				gather_start = G.time
			saw_gather = true
		elif saw_gather and gather_end < 0.0 and not sq.objective.is_empty():
			gather_end = G.time - gather_start
		if sq.paced:
			saw_pace = true
	var joined: bool = loose.squad != null   # the nearest squad with room takes him in
	var moved: bool = not sq.objective.is_empty() and (sq._centre().distance_to(start) > 4.0 or sq._centre().distance_to(sq.objective["pos"]) < 14.0)
	var released: bool = sq.living().all(func(m): return absf(m.speed - float(m.stats["speed"])) < 0.01) or sq.paced
	var ok: bool = saw_gather and joined and gather_end > 0.0 and gather_end <= 17.0 and saw_pace and moved and released and not sq.objective.is_empty()
	print("LEADERGATHER %s gathered=%s loose_joined=%s members=%d->%d gather_end=%.1fs paced=%s moved=%s objective=\"%s\"" % ["PASS" if ok else "FAIL", saw_gather, joined, size0, sq.living().size(), gather_end, saw_pace, moved, sq.objective.get("label", "none")])
	main.end_test()
