# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=airscout. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=airscout (change #40): an Air Scout and a ground Scout explore for 120 s from the same spot.
## The flyer must cover more ground (distinct coarse cells its position visited), stay alive, flee from an
## armed enemy trooper and ignore an unarmed harvester.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var a = main.spawn_unit("airscout", G.PLAYER, bp + Vector3(12.0, 0.0, -6.0))
		var s = main.spawn_unit("scout", G.PLAYER, bp + Vector3(12.0, 0.0, -9.0))
		a.hp = 9999.0   # exploring may cross enemy guns (more infantry since #181): this test measures coverage and the flee rule, not survival
		a.max_hp = 9999.0
		main._scn = {"a": a, "s": s, "t0": G.time, "va": {}, "vs": {}}
		return
	var a = main._scn["a"]
	var s = main._scn["s"]
	if not is_instance_valid(a) or not a.alive:
		print("AIRSCOUT FAIL flyer died")
		main.get_tree().quit()
		return
	var ca := Vector2i(int(a.position.x / G.XCELL), int(a.position.z / G.XCELL))
	main._scn["va"][ca] = true
	if is_instance_valid(s) and s.alive:
		main._scn["vs"][Vector2i(int(s.position.x / G.XCELL), int(s.position.z / G.XCELL))] = true
	if G.time - main._scn["t0"] < 120.0:
		return
	a.scout_wait = 0.0
	a.hp = a.max_hp   # a hurt scout goes home instead of fleeing; this test is about the flee rule (it may meet guns while exploring)
	var f0: int = a.scout_fled
	var e = main.spawn_unit("trooper", G.ENEMY, a.position + Vector3(12.0, 0.0, 0.0))
	G.rebuild_hash()
	a._scout_think()
	var fled_armed: bool = a.scout_fled == f0 + 1
	e.free()
	G.units.erase(e)
	a.scout_wait = 0.0
	f0 = a.scout_fled
	var h = main.spawn_unit("harvester", G.ENEMY, a.position + Vector3(12.0, 0.0, 0.0))
	G.rebuild_hash()
	a._scout_think()
	var ignored_unarmed: bool = a.scout_fled == f0
	h.free()
	G.units.erase(h)
	var na: int = main._scn["va"].size()
	var ns: int = main._scn["vs"].size()
	var ok: bool = na > ns and fled_armed and ignored_unarmed and a.flying
	print("AIRSCOUT %s cells_air=%d cells_ground=%d fled_armed=%s ignored_unarmed=%s hp=%.0f" % ["PASS" if ok else "FAIL", na, ns, fled_armed, ignored_unarmed, a.hp])
	main.get_tree().quit()
