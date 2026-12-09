# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=f4look. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._scn.is_empty():
		DisplayServer.window_set_title("TEST - f4 help")
		main.get_window().size = Vector2i(1280, 720)
		main.hud.help_panel.visible = false
		main.hud.toggle_features_panel()
		main._scn = {"n": 0}
		return
	if main.shot_taken and main.test_t > main.shot_at + 1.0:
		main.get_tree().quit()
