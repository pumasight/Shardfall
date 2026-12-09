# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=sensorlook. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


func tick(_delta: float) -> void:
	if main._scn.is_empty():
		DisplayServer.window_set_title("TEST - sensor beam")
		var bp: Vector3 = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
		var s = main.spawn_unit("sensor", G.PLAYER, bp + Vector3(14.0, 0.0, 8.0))
		main.spawn_unit("tank", G.PLAYER, s.position + Vector3(4.0, 0.0, 2.0))
		s.cmd_stop()
		main._add_sel(s)
		main.cam.position = s.position
		main.cam.dist = 55.0
		main.cam._apply()
		main.hud.help_panel.visible = false
		main._scn = {"s": s}
		return
	if main.shot_taken and main.test_t > main.shot_at + 1.0:
		main.get_tree().quit()
