# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=onecommander (docs/design/ONE-COMMANDER.md): only the first squad waits for the player; the others take
# posts, join his attack when near, go home to refill, and run themselves again after an order.
extends "res://scripts/tests/test_base.gd"

var st
var hq
var sqs: Array = []


func _secs(n: int) -> void:
	for i in n:
		G.time += 1.0
		G.rebuild_hash()
		st.lead._t = 1.0
		st.lead.think(0.0, st)


func _put(sq, at: Vector3, order := "idle") -> void:
	var i := 0
	for m in sq.living():
		m.position = at + Vector3(i * 1.5, 0.0, 0.0)
		m.order = order
		m.target = null
		i += 1
	G.rebuild_hash()


func _order(sq, type: String, at: Vector3) -> void:
	G.issue(G.PLAYER, {"type": type, "units": [sq.leader], "pos": at})


func tick(_delta: float) -> void:
	st = G.staff[G.PLAYER]
	hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	G.Truce.active = false
	G.Features.FORCED_ON = PackedStringArray(["one_commander", "supply"])
	for team in 2:
		for u in G.units_of(team):
			if u.weapon != "":
				u.alive = false
	G.squads[G.PLAYER] = []
	for i in 5:
		var sq = G._new_squad(G.PLAYER)
		for k in 3:
			var u = main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(8.0 + k * 2.0, 0.0, 6.0 + i * 2.0))
			if u.squad != null:
				u.squad.remove(u)
			sq.add(u)
		sqs.append(sq)
	if G.units_of(G.PLAYER, "harvester").is_empty():
		main.spawn_unit("harvester", G.PLAYER, hq.position + Vector3(-20.0, 0.0, 12.0))
	var foe_hq = G.nearest_building(G.ENEMY, "hq", hq.position)
	var res := {}
	var boss = sqs[0]
	var crew = st.lead.crew
	res["who"] = crew.commander() == boss and not boss.is_automatic() and sqs.slice(1).all(func(q): return q.is_automatic())
	_secs(14)
	var jobs: Array = sqs.map(func(q): return q.auto_job)
	res["posts"] = jobs == ["free", "base", "harvester", "forward", "forward"] and boss.role == "defense"

	# his attack: the two at the forward post are near and join, base and harvester guards stay
	var spot: Vector3 = hq.position.lerp(foe_hq.position, 0.4)
	_put(boss, spot)
	_put(sqs[3], spot + Vector3(20.0, 0.0, 0.0))
	_put(sqs[4], hq.position)   # too far to join
	var old_hold: Vector3 = sqs[3].hold_pos
	_order(boss, "amove", foe_hq.position)
	_secs(1)
	res["join"] = crew.joined.keys() == [sqs[3]] and sqs[3].living().all(func(m): return m.order == "amove")
	_put(sqs[4], spot + Vector3(-20.0, 0.0, 0.0))   # he passes them on the way
	_secs(1)
	res["passes"] = crew.joined.size() == 2
	res["stay"] = sqs[1].role == "defense" and sqs[2].role == "escort"
	# the staff does not turn the joined squads into a hold, and they are not called away
	var foe = main.spawn_unit("tank", G.ENEMY, hq.position + Vector3(-10.0, 0.0, 0.0))
	foe.visible = true
	_put(sqs[1], hq.position)
	_secs(1)
	res["not_called"] = st.lead.called.has(sqs[1]) and not st.lead.called.has(sqs[3]) and not st.lead.called.has(boss)
	foe.alive = false
	_secs(10)
	# he pulls back with a plain move: they go back to what they did
	_put(boss, spot, "amove")
	_order(boss, "move", hq.position)
	res["back"] = crew.joined.is_empty() and sqs[3].auto_job == "forward" and sqs[3].holding and sqs[3].hold_pos == old_hold
	# the attack ends by itself when his men have nothing left to do
	_put(sqs[3], spot)
	_put(boss, spot)
	_order(boss, "amove", spot)
	_secs(1)
	var again: bool = crew.joined.has(sqs[3])
	_put(boss, spot)
	_secs(12)
	res["ends"] = again and crew.joined.is_empty() and crew.push == null

	# low on supply: home, refill, back to the same place
	var post: Vector3 = sqs[3].hold_pos
	_put(sqs[3], spot)
	for m in sqs[3].living():
		m.supply = 20.0
	_secs(1)
	res["goes_home"] = crew.refill.has(sqs[3]) and sqs[3].hold_pos.distance_to(hq.position) < G.Supply.BASE_RADIUS
	for m in sqs[3].living():
		m.supply = 100.0
	_secs(1)
	res["refilled"] = crew.refill.is_empty() and sqs[3].hold_pos == post and sqs[3].auto_job == "forward"
	# the player's squad is never sent home
	for m in boss.living():
		m.supply = 5.0
	_put(boss, spot)
	_secs(1)
	res["not_the_boss"] = not crew.refill.has(boss)

	# a plain order to another squad: his for now, then it runs itself again; a Hold stays
	_order(sqs[4], "move", spot)
	_put(sqs[4], spot)
	_secs(20)
	var kept: bool = sqs[4].yours
	_secs(15)
	res["runs_again"] = kept and not sqs[4].yours and sqs[4].is_automatic()
	G.issue(G.PLAYER, {"type": "squad_hold", "units": [sqs[4].leader], "pos": spot})
	_put(sqs[4], spot)
	_secs(60)
	res["hold_stays"] = sqs[4].holding and sqs[4].auto_job == ""

	# he falls: the next one is the player's
	for m in boss.living():
		m.alive = false
	res["next"] = crew.commander() == sqs[1] and not sqs[1].is_automatic()
	# switched off: three wait, as before
	G.Features.FORCED_ON = PackedStringArray()
	res["off"] = not sqs[2].is_automatic() and sqs[3].is_automatic()
	print("onecommander: %s jobs %s" % [res, jobs])
	print("onecommander: PASS" if res.values().all(func(v): return v) else "onecommander: FAIL")
	main.end_test()
