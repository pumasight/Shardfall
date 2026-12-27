# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=medicleave (Tim's playtest 2026-12-27): medics leave when their squad leaves, also with a wounded stranger
# beside them, and walk home when the squad is destroyed.
extends "res://scripts/tests/test_base.gd"

var n := 0
var hq: Vector3
var way: Vector3
var sq
var meds := []
var stranger
var ok := {}
var walked := 0.0


func _at(d: float) -> Vector3:
	return G.cell_center(G.nearest_open(G.cell_of(hq + way * d)))


func _far(p: Vector3) -> int:
	return roundi(meds.map(func(m): return m.position.distance_to(p)).max())


func tick(_delta: float) -> void:
	n += 1
	if n == 1:
		hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
		way = (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - hq).normalized()
		for u in G.units_of(G.PLAYER) + G.units_of(G.ENEMY):
			if u.weapon != "":
				u.alive = false
		G.squads[G.PLAYER] = []
		for i in 4:
			main.spawn_unit("trooper", G.PLAYER, _at(60.0) + Vector3(i * 1.2, 0.0, 0.0))
		sq = G.squads_for(G.PLAYER)[0]
		sq.locked = false
		for i in 2:
			var m = main.spawn_unit("medic", G.PLAYER, _at(60.0) + Vector3(i * 1.2, 0.0, 2.0))
			if m.squad == null:
				sq.add(m)
			meds.append(m)
		stranger = main.spawn_unit("trooper", G.PLAYER, _at(60.0) + Vector3(0.0, 0.0, 4.0))
		if stranger.squad != null:
			stranger.squad.remove(stranger)
	if is_instance_valid(stranger) and stranger.alive:
		stranger.hp = 5.0   # never gets well
		if stranger.squad != null:
			stranger.squad.remove(stranger)
	if n == 60:
		for m in sq.living():
			if m.kind == "trooper":
				m.hp = m.max_hp * 0.6
		G.issue(G.PLAYER, {"type": "move", "units": sq.living().filter(func(m): return m.kind != "medic"), "pos": _at(20.0), "auto": true, "from_squad": true})
	if n == 60 * 14:
		print("medicleave: squad walked, farthest medic %d m from the officer" % _far(sq.leader.position))
		ok["follow"] = _far(sq.leader.position) <= 14
		stranger.alive = false
		for m in sq.living():   # back out, then the fighters fall
			m.position = _at(60.0)
			m.order = "idle"
		for m in sq.living():
			if m.kind != "medic":
				m.alive = false
	if n == 60 * 30:
		print("medicleave: squad destroyed, farthest medic %d m from the Command Center" % _far(hq))
		ok["home"] = _far(hq) <= 24
		print("medicleave: PASS" if not ok.values().has(false) else "medicleave: FAIL")
		main.end_test()
