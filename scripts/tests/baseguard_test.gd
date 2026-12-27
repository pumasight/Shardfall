# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=baseguard: with no orders the first squad guards the base and the next a harvester, each as a whole;
# the game picks no single men out of a squad with an officer; men on base guard can still refill a forward squad.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	var res := {}
	for u in G.units_of(G.PLAYER) + G.units_of(G.ENEMY):
		if u.weapon != "" or u.kind == "harvester":
			u.alive = false
	G.squads[G.PLAYER] = []
	G.HarvGuard.reset()
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	main.spawn_unit("harvester", G.PLAYER, hq.position + Vector3(24.0, 0.0, 10.0))
	var men: Array = []
	for i in 10:
		men.append(main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(-9.0 + i * 2.0, 0.0, 9.0)))
	for i in 300:   # half a minute, with a man of the first squad stepping back into line now and then
		if i % 60 == 0:
			men[1].order = "move"
		elif i % 60 == 15:
			men[1].order = "idle"
		G.tick(0.1)
	var list: Array = G.squads[G.PLAYER]
	res["two_squads"] = list.size() == 2 and men.all(func(m): return m.squad != null)
	res["base"] = list[0].role == "defense" and list[0].living().size() == 7
	var seen := str(list.map(func(q): return [q.role, q.living().size(), q.holding]))
	res["harvester"] = list.size() > 1 and list[1].role == "escort"
	res["whole"] = men.all(func(m): return m.guard_of == null)
	for m in men:
		m.order = "idle"
		m.target = null
	res["spare"] = not G.Reinforce.spares(G.PLAYER, hq.position + Vector3(90.0, 0.0, 90.0)).is_empty()
	list[0].order_from_player()   # yours now: nobody borrows its men
	list[0].holding = true
	res["yours_kept"] = G.Reinforce.spares(G.PLAYER, hq.position + Vector3(90.0, 0.0, 90.0)).is_empty()
	# the bigger squad guards the base, whoever is ready first
	for m in men:
		m.alive = false
	G.squads[G.PLAYER] = []
	for n in [2, 5]:
		var sq = G._new_squad(G.PLAYER)
		for i in n:
			var m = main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(-6.0 + i * 2.0, 0.0, 9.0 + n))
			if m.squad != null:
				m.squad.remove(m)
			sq.add(m)
	var lead = G.staff[G.PLAYER].lead
	lead._idle[G.squads[G.PLAYER][0]] = 60.0
	lead._guard_home(1.0)
	lead._idle[G.squads[G.PLAYER][1]] = 60.0
	lead._guard_home(1.0)
	res["biggest"] = G.squads[G.PLAYER].map(func(q): return q.role) == ["escort", "defense"]
	var ok: bool = res.values().all(func(v): return v)
	print("baseguard: %s" % res)
	print("baseguard: PASS" if ok else "baseguard: FAIL %s" % seen)
	main.end_test()
