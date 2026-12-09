# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=harvrouting (#173c): harvesters spread over fields, avoid a field with enemies near it, pick a free refinery.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	var fields: Array = G.crystals.filter(func(c): return not c.is_wreck and c.amount > 100.0)
	if fields.size() < 2:
		print("harvrouting: FAIL (need 2 fields, have %d)" % fields.size())
		main.end_test()
		return
	for u in G.units_of(G.PLAYER, "harvester") + G.units_of(G.ENEMY, "harvester"):   # start harvesters would count as workers
		u.hstate = "idle"
	var a = fields[0]
	var b = null
	for f in fields:   # a shard from a different field cluster
		if f.position.distance_to(a.position) >= 25.0:
			b = f
			break
	if b == null:
		print("harvrouting: FAIL (no second field cluster)")
		main.end_test()
		return
	var dir: Vector3 = (b.position - a.position)
	var dist := dir.length()
	# stand where field A's nearest shard is closer than B's, but by less than the crowding factor (1.7)
	var at: Vector3 = a.position
	for i in range(1, 100):
		var p: Vector3 = a.position + dir * (i / 100.0)
		var da := _min_d(fields, a, p)
		var db := _min_d(fields, b, p)
		if da > 1.0 and db / da <= 1.35 and db / da >= 1.1:
			at = p
			break
	var h = main.spawn_unit("harvester", G.PLAYER, at)
	var w1 = main.spawn_unit("harvester", G.PLAYER, a.position)
	var w2 = main.spawn_unit("harvester", G.PLAYER, a.position)
	for w in [w1, w2]:
		w.crystal = a
		w.hstate = "mining"
	var pos: Vector3 = h.position
	# 1) routing on: two workers on A push h to B (B is 1.5x as far, A costs 1.7x)

	var spread = h._find_crystal(pos, 1e9, 0.0)
	var ok_spread: bool = _near(spread, b)
	# 2) no crowding but a seen enemy tank near A: B again
	for w in [w1, w2]:
		w.crystal = null
		w.hstate = "idle"
	var e = main.spawn_unit("tank", G.ENEMY, a.position + Vector3(4.0, 0.0, 0.0))
	e.visible = true
	G.rebuild_hash()
	var avoid = h._find_crystal(pos, 1e9, 0.0)
	var ok_avoid: bool = _near(avoid, b) and G.side_sees(G.PLAYER, e.position, e.radius)
	e.position = Vector3(900.0, 0.0, 900.0)
	# 3) clear field, nothing crowded: nearest (A)
	var plain = h._find_crystal(pos, 1e9, 0.0)
	var ok_plain: bool = _near(plain, a)
	# 4) refinery choice returns an own refinery
	var r = G.HarvesterRouting.pick_refinery(h, G.HarvesterRouting.team_harvesters(G.PLAYER))
	var ok_ref: bool = r != null and r.team == G.PLAYER and r.kind == "refinery"
	print("harvrouting: on %s dist %.0f spread %s avoid %s plain %s refinery %s" % [str(G.Features.on("harvester_routing")), dist, str(ok_spread), str(ok_avoid), str(ok_plain), str(ok_ref)])
	print("harvrouting: PASS" if ok_spread and ok_avoid and ok_plain and ok_ref else "harvrouting: FAIL")
	main.end_test()


func _near(c, f) -> bool:
	return c != null and c.position.distance_to(f.position) < 20.0


func _min_d(fields: Array, f, p: Vector3) -> float:
	var m := INF
	for c in fields:
		if _near(c, f):
			m = minf(m, c.position.distance_to(p))
	return m
