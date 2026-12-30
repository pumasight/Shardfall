# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=autoturrets: the engineers build turrets and popups by themselves: with credits and power to spare, both
# kinds, spread out, never more than the limit, never closing the way out, and not at all with the switch off.
extends "res://scripts/tests/test_base.gd"

var T


func _run(secs: int) -> void:
	for i in secs / 2:
		G.time += 2.0
		T.tick(2.0)
		for b in T.guns():
			b.constructing = false


func tick(_delta: float) -> void:
	T = G.staff[G.PLAYER].turrets
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var foe = G.nearest_building(G.ENEMY, "hq", hq.position)
	var res := {}
	G.Features.FORCED_ON = PackedStringArray(["auto_turrets"])
	for kind in ["power", "power", "refinery", "barracks"]:
		G.money[0] = 9000
		main._auto_place(kind)
	for b in G.buildings_of(G.PLAYER):
		b.constructing = false
	for b in T.guns():
		b.alive = false
	var was: int = T.guns().size()

	G.Features.FORCED_ON = PackedStringArray()
	_run(100)
	res["off"] = T.guns().size() == was
	G.Features.FORCED_ON = PackedStringArray(["auto_turrets"])
	G.money[0] = 900
	_run(100)
	res["reserve"] = T.guns().is_empty()
	G.money[0] = 1100
	_run(2)
	res["first"] = T.guns().size() == 1 and T.guns()[0].kind == "turret" and G.money[0] == 600
	var way: float = foe.position.distance_to(hq.position)
	res["front"] = not T.guns().is_empty() and T.guns()[0].position.distance_to(foe.position) < way
	G.money[0] = 20000
	_run(2)
	res["gap"] = T.guns().size() == 1

	# hit in a corner: the next one goes there
	var ref = G.nearest_building(G.PLAYER, "power", foe.position)
	ref.hp -= 50.0
	_run(50)
	res["where_hit"] = T.guns().any(func(g): return g.position.distance_to(ref.position) <= 18.0)
	_run(600)
	var g: Array = T.guns()
	res["limit"] = g.size() == T.MOST
	res["both"] = g.filter(func(b): return b.kind == "popup").size() == 3
	var apart := true
	for a in g:
		for b in g:
			if a != b and a.position.distance_to(b.position) < 6.0:
				apart = false
	res["apart"] = apart
	res["power"] = G.has_power(G.PLAYER)
	var path: PackedVector3Array = G.find_path(hq.position + Vector3(0.0, 0.0, 12.0), foe.position)
	res["way_open"] = path.size() > 1 and path[-1].distance_to(foe.position) < 20.0

	# one falls: replaced. No power to spare: not
	g[0].alive = false
	_run(60)
	res["replaced"] = T.guns().size() == T.MOST
	T.guns()[0].alive = false
	for b in G.buildings_of(G.PLAYER):
		if b.kind == "power":
			b.alive = false
	_run(100)
	res["no_power"] = T.guns().size() == T.MOST - 1
	print("autoturrets: %s at %s" % [res, g.map(func(b): return [b.kind, Vector2i(b.position.x, b.position.z)])])
	print("autoturrets: PASS" if res.values().all(func(v): return v) else "autoturrets: FAIL")
	main.end_test()
