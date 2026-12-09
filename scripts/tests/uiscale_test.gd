# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=uiscale. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(delta: float) -> void:
	var want: float = G.Features.ui_scale()
	var got: float = main.get_window().content_scale_factor
	var cyc: bool = G.Features.next_ui_scale(1.0) == 1.25 and G.Features.next_ui_scale(2.0) == 1.0
	print("uiscale: setting %.2f window %.2f cycle ok %s" % [want, got, cyc])
	print("uiscale: PASS" if absf(want - got) < 0.01 and cyc else "uiscale: FAIL")
	main.get_tree().quit()
	return
