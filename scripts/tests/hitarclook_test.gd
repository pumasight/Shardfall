# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=hitarclook. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._scn.is_empty():
		DisplayServer.window_set_title("TEST - hit arc")
		var bp: Vector3 = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
		var tank = main.spawn_unit("tank", G.PLAYER, bp + Vector3(8.0, 0.0, 5.0))
		var e1 = main.spawn_unit("trooper", G.ENEMY, tank.position + Vector3(12.0, 0.0, -4.0))
		var e2 = main.spawn_unit("rocket", G.ENEMY, tank.position + Vector3(-3.0, 0.0, 14.0))
		tank.cmd_stop()
		e1.hp = 9999.0   # the tank would kill them before the shot
		e2.hp = 9999.0
		main._add_sel(tank)
		main.cam.position = tank.position
		main.cam.dist = 22.0
		main.cam._apply()
		main.hud.help_panel.visible = false
		main._scn = {"tank": tank, "e1": e1, "e2": e2}
		return
	if main.hud.obj_panel != null:
		main.hud.obj_panel.modulate.a = 0.0
	for e in G.units:
		e.visible = true
	if Engine.get_process_frames() % 20 == 0 and is_instance_valid(main._scn["e1"]) and is_instance_valid(main._scn["e2"]):
		G.HitArc.report(main._scn["tank"], main._scn["e1"], 8.0)
		G.HitArc.report(main._scn["tank"], main._scn["e2"], 25.0)
	if main.shot_taken and main.test_t > main.shot_at + 1.0:
		main.get_tree().quit()
