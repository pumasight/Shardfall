# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=enemysquads: the enemy leads through its officers (docs/design/UNIFIED-RULES.md step 2). Its squads stay
# whole through three waves and a defence, all men of a squad get the same goal, and one squad stays home when it can.
extends "res://scripts/tests/test_base.gd"

const SIZES := [6, 5, 3]


func _where(men: Array) -> Array:
	return men.map(func(u): return u.squad)


## Everybody back home and idle, as after a wave that came home.
func _home(men: Array, hq: Vector3) -> void:
	for i in men.size():
		var u = men[i]
		u.position = hq + Vector3(-14.0 + (i % 7) * 2.0, 0.0, 10.0 + (i / 7) * 2.0)
		u.order = "idle"
		u.plan = []
		u.waypoints.clear()
		u.target = null
	G.rebuild_hash()


func tick(_delta: float) -> void:
	var ai = main.ai
	var hq: Vector3 = G.nearest_building(G.ENEMY, "hq", Vector3.ZERO).position
	for u in G.units_of(G.ENEMY):
		if u.weapon != "":
			u.alive = false
	G.squads[G.ENEMY] = []
	var men: Array = []
	for n in SIZES:
		var sq = G._new_squad(G.ENEMY)
		for i in n:
			var u = main.spawn_unit("trooper", G.ENEMY, hq + Vector3(i, 0.0, 12.0))
			if u.squad != null:
				u.squad.remove(u)
			sq.add(u)
			men.append(u)
	var before := _where(men)
	var res := {"waves": 0, "whole": true, "together": true, "kept_home": true}
	for w in 3:
		_home(men, hq)
		ai.wave_t = 0.0
		ai.holds = 1   # no holding back twice in a row
		var n: int = ai.wave_n
		ai._attack()
		res["waves"] += ai.wave_n - n
		res["whole"] = res["whole"] and _where(men) == before
		var home := 0
		for sq in G.squads[G.ENEMY]:
			var orders := {}
			for m in sq.living():
				orders[m.order] = true
			if orders.has("idle"):
				home += 1
			res["together"] = res["together"] and orders.size() == 1
		res["kept_home"] = res["kept_home"] and home == 1
	_home(men, hq)
	ai.defend_cd = 0.0
	var foe = main.spawn_unit("trooper", G.PLAYER, hq + Vector3(6.0, 0.0, 16.0))
	ai.on_attacked(G.nearest_building(G.ENEMY, "hq", Vector3.ZERO), foe)
	res["defence"] = _where(men) == before and men.any(func(u): return u.order != "idle" or not u.plan.is_empty())
	var ok: bool = res["waves"] == 3 and res.values().all(func(v): return v)
	print("enemysquads: %s" % res)
	print("enemysquads: PASS" if ok else "enemysquads: FAIL")
	main.end_test()
