# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=sensor. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var tank = main.spawn_unit("tank", G.PLAYER, bp + Vector3(12.0, 0.0, -6.0))
		var e = main.spawn_unit("trooper", G.ENEMY, tank.position + Vector3(25.0, 0.0, 0.0))
		var s = main.spawn_unit("sensor", G.PLAYER, tank.position + Vector3(0.0, 0.0, 6.0))
		s.set_deployed(true)
		var deploy_ok: bool = absf(s.sight_now() - s.sight * G.SENSOR_DEPLOY_SIGHT) < 0.01 and s.speed == 0.0
		s.cmd_move(tank.position + Vector3(-10.0, 0.0, 0.0))
		var gap: float = tank.position.distance_to(e.position)
		main._scn = {"tank": tank, "e": e, "s": s, "t0": G.time, "hp0": e.hp, "gap": gap, "deploy_ok": deploy_ok, "still": s.position}
		print("SENSOR start gap=%.1f tank_sight=%.1f deploy_ok=%s" % [gap, tank.sight_now(), deploy_ok])
		return
	var tank = main._scn["tank"]
	var e = main._scn["e"]
	var s = main._scn["s"]
	var still: bool = s.position.distance_to(main._scn["still"]) < 0.01
	var hit: bool = (not is_instance_valid(e)) or (not e.alive) or e.hp < main._scn["hp0"]
	var ok: bool = main._scn["gap"] > 17.0 and main._scn["deploy_ok"] and still and hit
	if not hit and G.time - main._scn["t0"] < 60.0:
		return
	print("SENSOR %s gap=%.1f hit=%s deployed_still=%s deploy_ok=%s" % ["PASS" if ok else "FAIL", main._scn["gap"], hit, still, main._scn["deploy_ok"]])
	main.get_tree().quit()
