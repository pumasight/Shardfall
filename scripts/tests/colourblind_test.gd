# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=colourblind. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(delta: float) -> void:
	var cb: bool = G.Features.colourblind()
	var ok: bool = (G.TEAM_COLORS[1] == G.TEAM_COLORS_CB[1]) == cb and G.TEAM_COLORS_CB[1] != G.TEAM_COLORS_NORMAL[1]
	print("colourblind: setting %s enemy colour %s" % [cb, G.TEAM_COLORS[1]])
	print("colourblind: PASS" if ok else "colourblind: FAIL")
	main.get_tree().quit()
	return
