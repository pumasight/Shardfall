# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=autoscout. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=autoscout (Job change #113): a new scout and a new spy are spawned WITH a rally point and given no
## orders. The scout must leave the rally spot and explore; the spy must reach the enemy Command Center (HQ marked seen).
var _fair_units_was := true


func tick(_delta: float) -> void:
	if main._scn.is_empty():
		_fair_units_was = G.FAIR_UNITS
		G.FAIR_UNITS = false   # #205: fair vision is now the default; this test is about the spy's own autonomy, run it with the old targeting
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var rally: Vector3 = bp + Vector3(8.0, 0.0, 8.0)
		var sc = main.spawn_unit("scout", G.PLAYER, bp + Vector3(12.0, 0.0, -6.0), rally)
		var sp = main.spawn_unit("spy", G.PLAYER, bp + Vector3(12.0, 0.0, -9.0), rally)
		sp.hp = 9999.0
		sp.max_hp = 9999.0
		var hq = G.nearest_building(G.ENEMY, "hq", bp)
		hq.seen = true
		main._scn = {"sc": sc, "sp": sp, "t0": G.time, "rally": rally, "cells": {}}
		return
	var sc = main._scn["sc"]
	var sp = main._scn["sp"]
	if is_instance_valid(sc) and sc.alive:
		main._scn["cells"][Vector2i(int(sc.position.x / G.XCELL), int(sc.position.z / G.XCELL))] = true
	var arrived: bool = is_instance_valid(sp) and sp.alive and G.Spies.arrived(sp, G.ENEMY)
	var el: float = G.time - main._scn["t0"]
	if not arrived and el < 150.0:
		return
	var far_from_rally: bool = is_instance_valid(sc) and sc.position.distance_to(main._scn["rally"]) > 25.0
	var ok: bool = arrived and (main._scn["cells"].size() >= 3 or far_from_rally)
	print("AUTOSCOUT %s spy_arrived=%s scout_cells=%d scout_far=%s t=%.0f" % ["PASS" if ok else "FAIL", arrived, main._scn["cells"].size(), far_from_rally, el])
	G.FAIR_UNITS = _fair_units_was   # no state leaks into the next mode of a batch
	main.end_test()
