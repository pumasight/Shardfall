# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=tips. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"done": true}
	var T := preload("res://scripts/tips.gd")
	var Gd := preload("res://scripts/guide.gd")
	T.path = "user://tips_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(T.path))
	T.reset()
	var ok := {}
	var h = null
	for u in G.units:
		if u.team == 0 and u.kind == "harvester":
			h = u
	ok["has_harvester"] = h != null
	ok["tip_picked"] = T.pick(G, [h]) == "harvester"
	T.mark("harvester")
	ok["not_again"] = T.pick(G, [h]) != "harvester"
	T.reset()
	T._loaded = false
	ok["remembered_on_disk"] = T.seen("harvester")
	ok["guide_level1"] = Gd.should_show({"id": 1})
	ok["guide_only_level1"] = not Gd.should_show({"id": 2})
	T.mark(Gd.KEY)
	ok["guide_once"] = not Gd.should_show({"id": 1})
	var listed := 0
	for sec in preload("res://scripts/helppanel.gd").entries():
		for r in sec["resolved"]:
			if r[1] == T.TIPS["low_power"]:
				listed += 1
	ok["tips_in_help"] = listed == 1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(T.path))
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("TIPS %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()
