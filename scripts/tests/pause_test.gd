# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=pause. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._ps.is_empty():
		for u in G.units:
			if u.team == G.PLAYER:
				u.cmd_stop()
		var t = main.spawn_unit("tank", G.PLAYER, Vector3(18.0, 0.0, 153.0))
		main._toggle_pause()
		t.cmd_move(Vector3(52.0, 0.0, 153.0))
		main._ps = {"u": t, "start": t.position, "phase": 0, "t0": main.test_t}
		print("PAUSE started paused=%s" % G.paused)
		return
	var u = main._ps["u"]
	if not is_instance_valid(u) or not u.alive:
		print("PAUSE FAIL unit died")
		main.get_tree().quit()
		return
	if main._ps["phase"] == 0 and main.test_t - main._ps["t0"] >= 3.0:
		var moved: float = u.position.distance_to(main._ps["start"])
		main._ps["frozen"] = moved < 0.01
		print("PAUSE frozen=%s moved_while_paused=%.3f" % [main._ps["frozen"], moved])
		main._toggle_pause()
		main._ps["phase"] = 1
		main._ps["t1"] = main.test_t
		main._ps["start2"] = u.position
		return
	if main._ps["phase"] == 1 and main.test_t - main._ps["t1"] >= 3.0:
		var moved2: float = u.position.distance_to(main._ps["start2"])
		var ok: bool = main._ps["frozen"] and moved2 > 1.0
		print("PAUSE %s frozen=%s moved_after_resume=%.2f" % ["PASS" if ok else "FAIL", main._ps["frozen"], moved2])
		main.get_tree().quit()
