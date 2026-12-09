# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=steer. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._steer.is_empty():
		main._steer = {"units": [], "prev": [], "slip": [], "backs": [], "done": []}
		for u in G.units:
			if u.team == G.PLAYER:
				u.cmd_stop()
		for b in G.buildings:
			if b.team == G.PLAYER:
				print("BLD %s at (%.0f,%.0f)" % [b.kind, b.position.x, b.position.z])
		for k in OS.get_environment("STEER_UNITS").split(",") if OS.get_environment("STEER_UNITS") != "" else ["tank", "harvester", "buggy"]:
			var u = main.spawn_unit(k, G.PLAYER, Vector3(18.0, 0.0, 153.0 + 4.0 * main._steer["units"].size()))
			u.cmd_move(Vector3(52.0, 0.0, 153.0))
			main._steer["units"].append(u)
			main._steer["prev"].append(u.position)
			main._steer["slip"].append(0.0)
			main._steer["backs"].append(0)
			main._steer["done"].append(-1.0)
			print("PATH %s %s" % [k, u.path])
		return
	var all_done := true
	for i in main._steer["units"].size():
		var u = main._steer["units"][i]
		if not is_instance_valid(u):
			continue
		var mv: Vector3 = u.position - main._steer["prev"][i]
		main._steer["prev"][i] = u.position
		if u.back_t > 0.0 and u.back_t > 0.68:
			main._steer["backs"][i] += 1
		if mv.length() > 0.02 and u.back_t <= 0.0 and u.position.distance_to(u.path[u.path.size() - 1] if u.path.size() > 0 else u.position) > 2.5:
			var a := absf(wrapf(atan2(mv.x, mv.z) - u.rotation.y, -PI, PI))
			main._steer["slip"][i] = maxf(main._steer["slip"][i], rad_to_deg(a))
		if main._steer["done"][i] < 0.0:
			if u.position.distance_to(Vector3(52.0, 0.0, 153.0)) < 5.0 or u.order == "idle":
				main._steer["done"][i] = main.test_t
			else:
				all_done = false
	if all_done or main.test_t > 60.0:
		for i in main._steer["units"].size():
			var u = main._steer["units"][i]
			print("STEER %s arrived_at=%.1fs end=(%.1f,%.1f) max_slide_angle=%.0f deg backups=%d" % [u.kind, main._steer["done"][i], u.position.x, u.position.z, main._steer["slip"][i], main._steer["backs"][i]])
		main.get_tree().quit()
