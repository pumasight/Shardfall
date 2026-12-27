# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=supply: supply lines stage 1 (docs/design/SUPPLY.md): fighting drains, marching drains slowly,
# standing does not, the base refills, low and empty men fire slower but walk as fast; same rule for both sides.
extends "res://scripts/tests/test_base.gd"

const S = preload("res://scripts/supply.gd")


func _secs(n: int) -> void:
	for i in n:
		S.second()


func tick(_delta: float) -> void:
	var res := {}
	var was: int = main.LevelsScript.chosen
	var states: Dictionary = G.Features._snap["states"]
	states["supply"] = "on"
	main.LevelsScript.chosen = 4
	res["not_level_4"] = not S.on()
	main.LevelsScript.chosen = 101
	res["not_drills"] = not S.on()
	main.LevelsScript.chosen = 5
	res["level_5"] = S.on()

	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var far := Vector3(96.0, 0.0, 96.0)
	for team in 2:
		var u = main.spawn_unit("trooper", team, far + Vector3(team * 4.0, 0.0, 0.0))
		u.position = far
		u.order = "idle"
		u.moving = false
		_secs(60)
		res["stand_%d" % team] = u.supply == 100.0
		u.cmd_move(far + Vector3(0.0, 0.0, -60.0))
		for i in 300:   # five seconds of really walking
			u._physics_process(1.0 / 60.0)
		S.second()
		res["march_%d" % team] = u.position.distance_to(far) > 5.0 and absf(u.supply - (100.0 - 5.0 / 9.0)) < 0.1   # 15 minutes for all of it
		u.cmd_stop()
		u.position = far
		u.supply = 100.0
		var t := 0.0
		while u.supply > 0.0 and t < 200.0:
			S.fired(u, u.rof)
			t += u.rof
		res["fight_%d" % team] = absf(t - 90.0) <= u.rof + 0.01
		u.supply = 29.0
		var low: float = S.reload_mult(u)
		u.supply = 0.0
		res["slow_%d" % team] = absf(low - 1.0 / 0.75) < 0.01 and absf(S.reload_mult(u) - 1.0 / 0.3) < 0.01
		u.supply = 30.0
		res["fine_%d" % team] = S.reload_mult(u) == 1.0
		u.alive = false

	# a real shot goes through the same rule
	var gun = main.spawn_unit("trooper", G.PLAYER, far)
	var foe = main.spawn_unit("trooper", G.ENEMY, far + Vector3(4.0, 0.0, 0.0))
	var truce: bool = G.Truce.active
	G.Truce.active = false
	gun.supply = 0.0
	gun.target = foe
	gun.cooldown = 0.0
	gun.aim_t = 0.0
	for i in 60:
		if gun.cooldown <= 0.0:
			gun._fire_at(0.1)
	res["shot"] = gun.cooldown > gun.rof * 2.5
	gun.supply = 50.0
	gun.cooldown = 0.0
	gun._fire_at(0.1)
	res["shot_drains"] = gun.supply < 50.0
	G.Truce.active = truce

	gun.target = null
	gun.supply = 10.0
	gun.position = hq.position + Vector3(20.0, 0.0, 0.0)
	_secs(30)
	res["refill"] = gun.supply == 100.0

	var med = main.spawn_unit("medic", G.PLAYER, far)
	med.march_t = 60.0
	_secs(60)
	res["medic"] = med.supply == 100.0 and not S.uses(med)

	gun.supply = 40.0
	res["squad"] = gun.squad == null or S.of_squad(gun.squad) <= 100.0
	var e: Array = preload("res://scripts/savegame.gd")._units_out().filter(func(x): return x.get("supply", 100.0) == 40.0)
	res["saved"] = e.size() == 1

	states["supply"] = "off"
	gun.supply = 0.0
	S.fired(gun, 1.0)
	res["off"] = not S.on() and S.reload_mult(gun) == 1.0
	states.erase("supply")
	res["default_off"] = not S.on()   # until the trucks exist (stage 2)
	main.LevelsScript.chosen = was
	var ok: bool = res.values().all(func(v): return v)
	print("supply: %s" % res)
	print("supply: PASS" if ok else "supply: FAIL")
	main.end_test()
