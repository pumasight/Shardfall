# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=saveloadcont. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const CONT_FRAMES := 2400
const CONT_SPLIT := 1200
const ReplayRec = preload("res://scripts/replay.gd")      # Job change #95: replays

func tick(_delta: float) -> void:
	var SG = preload("res://scripts/savegame.gd")
	SG.dir = "user://save_test/"
	var f: int = ReplayRec.frame
	if f == CONT_SPLIT and OS.get_environment("ROUNDTRIP") == "1" and not main._cont_rt_done:
		main._cont_rt_done = true
		call_deferred("_cont_roundtrip")
	if f >= CONT_FRAMES or G.game_over:
		# Test-only comparison: floats are rounded to 1e-9 first, so float residue (about 1e-17 in think_t,
		# or 1 ulp in a crystal amount) does not count as lost state. Replay still checks exact state.
		var rounded_hash: int = str(JSON.stringify(main._round_floats(SG.capture(main)))).hash()
		print("CONT DONE frame=%d hash=%d" % [f, rounded_hash])
		var dump: String = OS.get_environment("DUMP")   # optional: write the final state to a file to diff two runs
		if dump != "":
			var fa := FileAccess.open(dump, FileAccess.WRITE)
			fa.store_string(JSON.stringify(SG.capture(main), "  "))
			fa.close()
		main.get_tree().quit(0)
