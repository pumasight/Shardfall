# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=fieldbars. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #173 SHARDFALL_TEST=fieldbars: half-full field = half bar in the middle colour, an emptied one is "empty",
## an unseen one gives no text, a remembered one shows the last known amount, hover text counts the amounts, switch works.
func tick(_delta: float) -> void:
	G.CrystalBars.reset()
	var CB = G.CrystalBars
	var fs: Array = CB.fields()
	var f: Dictionary = fs[0]
	var start := 0.0
	for n in f["nodes"]:
		n.amount = n.start_amount
		start += n.amount
	var full: Dictionary = CB.info(f, 2)
	for n in f["nodes"]:
		n.amount = n.start_amount * 0.5
	var half: Dictionary = CB.info(f, 2)
	var half_ok: bool = absf(half["frac"] - 0.5) < 0.01 and CB.colour(half["frac"]) == CB.YELLOW and CB.colour(full["frac"]) == CB.BLUE
	var cols_ok: bool = CB.colour(0.2) == CB.ORANGE and CB.colour(0.05) == CB.RED
	var txt: String = CB.text_for(f, 2)
	var txt_ok: bool = txt.begins_with("Crystal field: ") and txt.find(" of ") > 0 and txt.find("harvesters working it") > 0
	var fog_none: bool = CB.text_for(f, 0) == ""
	for n in f["nodes"]:
		n.amount = 1.0   # changes while out of sight
	var remembered: Dictionary = CB.info(f, 1)
	var mem_ok: bool = absf(remembered["frac"] - 0.5) < 0.01 and not remembered["live"] and CB.text_for(f, 1).find("last seen") > 0
	for n in f["nodes"]:
		n.amount = 0.0
	var empty_ok: bool = CB.info(f, 2)["empty"] and CB.text_for(f, 2) == "Crystal field: used up"
	var one_per_field: bool = fs.size() <= G.crystals.size() and fs.size() >= 1
	G.Features.on("crystal_bars")
	G.Features._snap["states"]["crystal_bars"] = "off"
	var off_ok: bool = not CB.on()
	G.Features._snap["states"].erase("crystal_bars")
	var mode_ok: bool = CB.next_mode("always") == "near" and CB.next_mode("near") == "always"
	var grp := G.crystals.size() > 0 and CB.near_shown(f, {"frac": 1.0}, []) == false
	var ok: bool = half_ok and cols_ok and txt_ok and fog_none and mem_ok and empty_ok and one_per_field and off_ok and mode_ok and grp
	print("FIELDBARS %s half=%s cols=%s text=%s fog=%s memory=%s empty=%s fields=%d off=%s mode=%s near=%s" % ["PASS" if ok else "FAIL", half_ok, cols_ok, txt_ok, fog_none, mem_ok, empty_ok, fs.size(), off_ok, mode_ok, grp])
	main.get_tree().quit()
