# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=camnav. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const CamNav = preload("res://scripts/cam_nav.gd")   # #179

## Job change #179: camera return swaps back and forth, a double-tap of a group number is detected only within the
## window, squads cycle in both directions, and the new keys are in the keymap with no conflicts.
func tick(_delta: float) -> void:
	var ok := {}
	var KM := preload("res://scripts/keymap.gd")
	CamNav.reset()
	var fake := Node3D.new()
	fake.position = Vector3(1, 0, 2)
	ok["no_back_yet"] = not CamNav.go_back(fake)
	CamNav.remember(fake.position)
	fake.position = Vector3(50, 0, 60)
	ok["back"] = CamNav.go_back(fake) and fake.position == Vector3(1, 0, 2)
	ok["back_again"] = CamNav.go_back(fake) and fake.position == Vector3(50, 0, 60)
	CamNav.reset()
	ok["tap1"] = not CamNav.tap(3, 1000)
	ok["tap2"] = CamNav.tap(3, 1300)
	ok["tap3_new_pair"] = not CamNav.tap(3, 1400)
	ok["other_number"] = not CamNav.tap(4, 1500)
	ok["too_slow"] = not CamNav.tap(4, 2500)
	# a tiny stand-in squad: only living() and name are used
	var Fake := GDScript.new()
	Fake.source_code = "extends RefCounted\nvar name := ''\nvar m := []\nfunc living(): return m\n"
	Fake.reload()
	var live := [Node3D.new()]
	var list := []
	for nm in ["Alpha", "Bravo", "Charlie"]:
		var f = Fake.new()
		f.name = nm
		f.m = live if nm != "Bravo" else []
		list.append(f)
	CamNav.reset()
	var a = CamNav.cycle_squad(list, 1)
	var b = CamNav.cycle_squad(list, 1)
	var c = CamNav.cycle_squad(list, 1)
	var d = CamNav.cycle_squad(list, -1)
	ok["cycle"] = a.name == "Alpha" and b.name == "Charlie" and c.name == "Alpha" and d.name == "Charlie"
	ok["none"] = CamNav.cycle_squad([], 1) == null
	for id in ["camback", "squadnext", "squadprev"]:
		ok["row_" + id] = KM.bound_key(id) != 0
	ok["no_conflicts"] = KM.conflicts().is_empty()
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("CAMNAV %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main.get_tree().quit(0 if all_ok else 1)
