# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=spotlook. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


## #121 look shot: a selected tank shot at from two sides, so two red arrows are on screen.
## Window titled "TEST - hit arc"; the shot is taken by SHARDFALL_SHOT; then the game quits.
## Window titled "TEST - spot markers"; SHARDFALL_SHOT takes the picture; then the game quits.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		DisplayServer.window_set_title("TEST - spot markers")
		G.money[0] = 99999
		var bp: Vector3 = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
		if G.nearest_building(G.PLAYER, "barracks", Vector3.ZERO) == null:
			main.spawn_building("barracks", G.PLAYER, G.cell_of(bp) + Vector2i(-9, 0), true)
		main.start_place("turret")
		main.cam.position = bp
		main.cam.dist = 45.0
		main.cam._apply()
		main.hud.help_panel.visible = false
		main._scn = {"on": true}
		return
	if main.hud.obj_panel != null:
		main.hud.obj_panel.modulate.a = 0.0
	if main.shot_taken and main.test_t > main.shot_at + 1.0:
		main.get_tree().quit()
