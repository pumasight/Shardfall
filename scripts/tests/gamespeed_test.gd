# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=gamespeed. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._ps.is_empty():
		for u in G.units:
			if u.team == G.PLAYER:
				u.cmd_stop()
		var t = main.spawn_unit("tank", G.PLAYER, Vector3(18.0, 0.0, 153.0))
		main._ps = {"u": t, "i": 0, "res": [], "t0": main.test_t, "p0": t.position}
		G.Features.snapshot()
		G.Features._snap["states"]["slow_for_fights"] = "off"   # this test measures raw speed ratios
		main._set_speed(0.5)
		t.cmd_move(Vector3(200.0, 0.0, 153.0))
		return
	if main.test_t - main._ps["t0"] < 2.0:
		return
	var u = main._ps["u"]
	var steps := [0.5, 1.0, 2.0, 4.0]
	main._ps["res"].append(u.position.distance_to(main._ps["p0"]))
	main._ps["i"] += 1
	if main._ps["i"] < steps.size():
		main._set_speed(steps[main._ps["i"]])
		main._ps["p0"] = u.position
		main._ps["t0"] = main.test_t
		return
	var r: Array = main._ps["res"]
	var ratio_ok: bool = r[0] > 0.5 and absf(r[1] / r[0] - 2.0) < 0.3 and absf(r[2] / r[1] - 2.0) < 0.3 and absf(r[3] / r[2] - 2.0) < 0.3
	main._set_speed(4.0); main._step_speed(1)
	var top: bool = G.sim_speed == 4.0
	main._step_speed(-1); main._step_speed(-1); main._step_speed(-1); main._step_speed(-1)
	var bottom: bool = G.sim_speed == 0.5
	main._set_speed(0.25); main._step_speed(-1)
	var from_slow: bool = G.sim_speed == 0.5
	main._set_speed(1.0)
	var ok: bool = ratio_ok and top and bottom and from_slow and main.speed_label != null and not main.speed_label.visible
	print("GAMESPEED %s dist=%s clamp_top=%s clamp_bottom=%s from_slowmo=%s" % ["PASS" if ok else "FAIL", str(r), top, bottom, from_slow])
	main.get_tree().quit()
