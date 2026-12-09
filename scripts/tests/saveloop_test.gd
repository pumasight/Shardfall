# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=saveloop. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


func tick(_delta: float) -> void:
	var SG = preload("res://scripts/savegame.gd")
	if not main._sl.has("saved") and G.time >= 60.0:
		SG.dir = "user://save_test/"
		main._sl = {"saved": true, "t": G.time, "money": G.money.duplicate(), "u": G.units.size(), "b": G.buildings.size(), "d": SG.capture(main)}
		SG.write(main._sl["d"], "loop")
	elif main._sl.has("saved") and not main._sl.has("loaded") and G.time >= 90.0:
		main._sl["loaded"] = true
		SG.apply(SG.read("loop"), main)
		main._sl["ok_t"] = absf(G.time - main._sl["t"]) < 0.01
		main._sl["ok_money"] = G.money == main._sl["money"]
		main._sl["ok_u"] = G.units.size() == main._sl["u"]
		main._sl["ok_b"] = G.buildings.size() == main._sl["b"]
		main._sl["t_after"] = G.time
	elif main._sl.has("loaded") and G.time >= main._sl["t_after"] + 30.0 and not main._sl.has("done"):
		main._sl["done"] = true
		var ok: bool = main._sl["ok_t"] and main._sl["ok_money"] and main._sl["ok_u"] and main._sl["ok_b"]
		print("SAVELOOP %s t=%s money=%s units=%s buildings=%s ran_on=%.0fs" % ["PASS" if ok else "FAIL", main._sl["ok_t"], main._sl["ok_money"], main._sl["ok_u"], main._sl["ok_b"], G.time - main._sl["t_after"]])
		main.get_tree().quit()
