# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=leaderspread. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #111 step 4 SHARDFALL_TEST=leaderspread: spread() puts 6 troopers that stand in one clump onto
## distinct posts around the objective (min pairwise gap grows), and the objective/role is kept.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"running": true}
	G.squads[G.PLAYER] = []
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var spot: Vector3 = G.cell_center(G.nearest_open(G.cell_of(hq.position + Vector3(20.0, 0.0, 20.0))))
	for i in 6:
		main.spawn_unit("trooper", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(spot + Vector3((i % 3) * 1.0, 0.0, (i / 3) * 1.0)))))
	var sq = G.squads[G.PLAYER][0]
	var list: Array = sq.living()
	var gap := func() -> float:
		var best := INF
		for a in list:
			for b in list:
				if a != b:
					best = minf(best, a.position.distance_to(b.position))
		return best
	var before: float = gap.call()
	sq.objective = {"kind": "home", "target": null, "pos": spot, "label": "test post"}
	sq.Goals.spread(sq, spot)
	for i in 400:
		await main.get_tree().physics_frame
	var after: float = gap.call()
	var kept: bool = not sq.objective.is_empty()
	var ok: bool = list.size() >= 4 and after > before + 1.0 and kept
	print("LEADERSPREAD %s members=%d min_gap %.1f -> %.1f objective_kept=%s" % ["PASS" if ok else "FAIL", list.size(), before, after, kept])
	main.get_tree().quit()
