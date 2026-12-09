# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=leadermortar. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"running": true}
	main._clear_squads()   # #181: also detaches the start units, whose company would otherwise own them
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position
	var toward := (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - base).normalized()
	var side := Vector3(-toward.z, 0.0, toward.x)
	var mp: Vector3 = G.cell_center(G.nearest_open(G.cell_of(base + toward * 22.0)))
	var mortar = main.spawn_unit("mortar", G.PLAYER, mp)
	for i in 3:
		main.spawn_unit("trooper", G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(base + toward * 14.0 + side * (i * 2.0)))))
	var guards: Array = []
	var took := ""
	var t0: float = G.time
	while G.time - t0 < 70.0:
		await main.get_tree().physics_frame
		for q in G.squads[G.PLAYER]:
			if not q.objective.is_empty() and q.objective["kind"] == "mortar" and not q.gathering:
				took = q.objective["label"]
				guards = q.living()
		if took != "":
			break
	var foe = null
	var met := false
	var closest := INF
	if took != "":
		foe = main.spawn_unit("trooper", G.ENEMY, G.cell_center(G.nearest_open(G.cell_of(mortar.position + toward * 9.0))))
		var t1: float = G.time
		while G.time - t1 < 25.0 and not met:
			await main.get_tree().physics_frame
			for u in guards:
				if u.alive and is_instance_valid(foe):
					closest = minf(closest, u.position.distance_to(foe.position))
			met = not is_instance_valid(foe) or not foe.alive or closest < 8.0
	var ok: bool = took != "" and met
	print("LEADERMORTAR %s objective=\"%s\" guards=%d foe_met=%s closest_guard=%.1f m" % ["PASS" if ok else "FAIL", took, guards.size(), met, closest])
	main.get_tree().quit()
