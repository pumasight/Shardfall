# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=counters. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(delta: float) -> void:
	var probs: Array = G.Counters.problems()
	for pr in probs:
		print("counters: ", pr)
	var out_path := OS.get_environment("SHARDFALL_COUNTERS_OUT")
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(G.Counters.markdown())
	print("counters: PASS" if probs.is_empty() else "counters: FAIL")
	main.get_tree().quit()
	return
