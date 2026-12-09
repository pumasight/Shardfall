# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=lure. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=lure (change #46): an enemy trooper that can see a lure switches to it, even though a sensor
## (another target) stands closer to it. The lure is unarmed. PASS if the trooper's first target is the lure.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var c := Vector3(60.0, 0.0, 60.0)
		var lure = main.spawn_unit("lure", G.PLAYER, c + Vector3(12.0, 0.0, 0.0))
		main.spawn_unit("sensor", G.PLAYER, c + Vector3(0.0, 0.0, -8.0))
		var e = main.spawn_unit("trooper", G.ENEMY, c)
		var unarmed: bool = lure.weapon == "" and G.UNITS["lure"]["dmg"] == 0.0
		main._scn = {"lure": lure, "e": e, "first": "", "t0": G.time, "unarmed": unarmed}
		print("LURE start")
		return
	var e = main._scn["e"]
	if main._scn["first"] == "" and is_instance_valid(e) and e.target != null:
		main._scn["first"] = "lure" if e.target == main._scn["lure"] else "other"
	if main._scn["first"] == "" and G.time - main._scn["t0"] < 3.0:
		return
	var ok: bool = main._scn["first"] == "lure" and main._scn["unarmed"]
	print("LURE %s first_target=%s lure_unarmed=%s" % ["PASS" if ok else "FAIL", main._scn["first"], main._scn["unarmed"]])
	main.get_tree().quit()
