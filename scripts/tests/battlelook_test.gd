# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=battlelook. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._scn.is_empty():
		DisplayServer.window_set_title("TEST - battle card")
		for i in 5:
			main.spawn_unit("tank", G.PLAYER, Vector3(18.0 + i * 3.0, 0.0, 150.0))
		G.time = 100.0
		main.hud.set_card_folded("BATTLE", false)
		main.hud.help_panel.visible = false
		main._scn = {"n": 0}
		return
	main._scn["n"] += 1
	if main._scn["n"] % 20 == 0:
		G.time += 2.5   # a few readings so the marker moves off EVEN
	if main.shot_taken and main.test_t > main.shot_at + 1.0:
		main.get_tree().quit()
