# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=hunter. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"running": true}
	G.squads[G.PLAYER] = []
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position
	var toward := (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - base).normalized()
	var side := Vector3(-toward.z, 0.0, toward.x)
	for u in G.units:
		if u.team == G.PLAYER:
			u.hold_ground = true   # the rest of the army stays home, so only the hunters can reach the foe
	var Goals = preload("res://scripts/leader_goals.gd")
	var cell := func(p: Vector3) -> Vector3: return G.cell_center(G.nearest_open(G.cell_of(p)))
	var hidden = main.spawn_unit("mortar", G.PLAYER, cell.call(base - toward * 30.0))   # far from any enemy sight
	await main.get_tree().physics_frame
	Goals.note_shooters(G.ENEMY)
	var no_peek: bool = Goals._seen.get(G.ENEMY, {}).is_empty()
	var floor_ok: bool = Goals.Ranged.delay_for(G.ENEMY) >= Goals.Ranged.AI_DELAY_FLOOR and Goals.Ranged.delay_for(G.PLAYER) > 0.0
	var foe = main.spawn_unit("mortar", G.ENEMY, cell.call(base + toward * 75.0))
	main.spawn_unit("sensor", G.PLAYER, cell.call(base + toward * 58.0))   # gives the team real sight of it
	var t_seen := -1.0
	var took := ""
	var launched := false
	var t0: float = G.time
	while G.time - t0 < 20.0 and t_seen < 0.0:   # the team first sees the mortar, THEN the raiders are formed
		await main.get_tree().physics_frame
		Goals.note_shooters(G.PLAYER)
		if not Goals._seen.get(G.PLAYER, {}).is_empty():
			t_seen = G.time
	for i in 3:
		var bg = main.spawn_unit("buggy", G.PLAYER, cell.call(base + toward * 14.0 + side * (i * 2.0)))   # fast raiders
	t0 = G.time
	while G.time - t0 < 90.0 and took == "":
		await main.get_tree().physics_frame
		Goals.note_shooters(G.PLAYER)
		if t_seen < 0.0 and not Goals._seen.get(G.PLAYER, {}).is_empty():
			t_seen = G.time
		for q in G.squads[G.PLAYER]:   # the staff layer is tested elsewhere: the leader takes what it chooses
			if q.objective.is_empty() and q.living().size() >= 2 and Goals.fit(q):
				var o: Dictionary = Goals.choose(q)
				if o.get("kind", "") == "hunter":
					Goals.take(q, o)
			if q.objective.get("kind", "") == "hunter":
				took = q.objective["label"]
	var delay_ok: bool = t_seen >= 0.0
	var closest := INF
	var killed := false
	var t1: float = G.time
	while took != "" and G.time - t1 < 90.0 and not killed:
		await main.get_tree().physics_frame
		for q in G.squads[G.PLAYER]:
			if q.objective.get("kind", "") == "hunter":
				launched = launched or not q.gathering
				for u in q.living():
					if is_instance_valid(foe) and foe.alive:
						closest = minf(closest, u.position.distance_to(foe.position))
		killed = not is_instance_valid(foe) or not foe.alive
	var ok: bool = took != "" and no_peek and floor_ok and delay_ok and launched and (killed or closest < 12.0)
	print("HUNTER %s objective=\"%s\" no_peek=%s floor_ok=%s delay_ok=%s launched=%s killed=%s closest=%.1f m" % ["PASS" if ok else "FAIL", took, no_peek, floor_ok, delay_ok, launched, killed, closest])
	main.get_tree().quit()
