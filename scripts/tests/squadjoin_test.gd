# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=squadjoin. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #108 step 1 SHARDFALL_TEST=squadjoin: a new unit joins the nearby squad of its class, not just the
## last squad with room; tanks, troopers and long-range guns get separate squads. Instant.
func tick(_delta: float) -> void:
	G.free_officers = G.SquadScript.MAX_OFFICERS   # this is about who joins whom, not promotion
	for u in G.units.duplicate():
		if u.squad != null:
			u.squad.remove(u)
	G.squads[G.PLAYER] = []
	var near: Array = []
	for i in 8:   # 7 fill the first squad near home (the cap, #181), the 8th starts a second one far away
		near.append(main.spawn_unit("trooper", G.PLAYER, Vector3(20.0 + i, 0.0, 20.0) if i < 7 else Vector3(90.0, 0.0, 90.0)))
	var a = near[0].squad
	var b = near[7].squad
	a.remove(near[6])   # both squads now have room; B is the last one (the old rule's choice)
	var t = main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 23.0))
	var near_ok: bool = a != b and t.squad == a
	var tank = main.spawn_unit("tank", G.PLAYER, Vector3(22.0, 0.0, 26.0))
	var mortar = main.spawn_unit("mortar", G.PLAYER, Vector3(26.0, 0.0, 26.0))
	var class_ok: bool = tank.squad != a and tank.squad != b and mortar.squad != a and mortar.squad != tank.squad
	var tank2 = main.spawn_unit("buggy", G.PLAYER, Vector3(100.0, 0.0, 30.0))
	var sniper = main.spawn_unit("sniper", G.PLAYER, Vector3(28.0, 0.0, 26.0))
	var far_ok: bool = tank2.squad == tank.squad and sniper.squad == mortar.squad
	var ok: bool = near_ok and class_ok and far_ok
	print("SQUADJOIN %s near=%s classes_apart=%s same_class_reused=%s squads=%d" % ["PASS" if ok else "FAIL", near_ok, class_ok, far_ok, G.squads[G.PLAYER].size()])
	main.end_test()
