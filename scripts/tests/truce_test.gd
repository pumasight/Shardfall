# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=truce. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._scn.is_empty():
		# The old #51 test predates the #65 rules, which refuse attacks during a truce. Its attack step
		# checks the old "attack breaks the truce" path, so the new rules are switched off for this test.
		G.Features.FORCED_OFF = PackedStringArray(["truce_rules"])
		G.Truce.force = true
		G.Truce.reset(1)
		var a: Array = [G.Truce.next_start, G.Truce.rng.randf_range(G.Truce.LEN_MIN, G.Truce.LEN_MAX)]
		G.Truce.reset(2)
		var b: Array = [G.Truce.next_start, G.Truce.rng.randf_range(G.Truce.LEN_MIN, G.Truce.LEN_MAX)]
		var seeds_differ: bool = absf(a[0] - b[0]) > 0.01 and absf(a[1] - b[1]) > 0.01
		G.Truce.next_start = INF
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var p: Vector3 = bp + Vector3(30.0, 0.0, -10.0)
		var tank = main.spawn_unit("tank", G.PLAYER, p)
		var foe = main.spawn_unit("trooper", G.ENEMY, p + Vector3(8.0, 0.0, 0.0))
		var foe2 = main.spawn_unit("trooper", G.ENEMY, p + Vector3(-9.0, 0.0, 12.0))
		var ied = main._ied_at(p + Vector3(-9.0, 0.0, 22.0))
		G.Truce.start(12.0)
		foe2._begin(p + Vector3(-9.0, 0.0, 22.0), false)
		tank.cmd_move(p + Vector3(0.0, 0.0, -6.0))
		main._scn = {"tank": tank, "foe": foe, "foe2": foe2, "ied": ied, "t0": G.time, "ph": 0, "p": p, "seeds_differ": seeds_differ,
			"tank_hp": tank.hp, "foe_hp": foe.hp}
		print("TRUCE start active=%s seeds_differ=%s (%.0f/%.0f vs %.0f/%.0f)" % [G.Truce.active, seeds_differ, a[0], a[1], b[0], b[1]])
		return
	var tank = main._scn["tank"]
	var foe = main._scn["foe"]
	var dt: float = G.time - main._scn["t0"]
	if main._scn["ph"] == 0 and dt >= 9.0:
		main._scn["quiet"] = G.Truce.active and tank.hp == main._scn["tank_hp"] and is_instance_valid(foe) and foe.hp == main._scn["foe_hp"]
		main._scn["moved"] = tank.position.distance_to(main._scn["p"]) > 2.0
		main._scn["ied_hit"] = main._scn["ied"].triggered and (not is_instance_valid(main._scn["foe2"]) or not main._scn["foe2"].alive or main._scn["foe2"].hp < main._scn["foe2"].max_hp)
		main._scn["ph"] = 1
	elif main._scn["ph"] == 1 and dt >= 14.0:
		main._scn["ended"] = not G.Truce.active
		main._scn["ph"] = 2
	elif main._scn["ph"] == 2 and dt >= 21.0:
		main._scn["resumed"] = not is_instance_valid(foe) or not foe.alive or foe.hp < main._scn["foe_hp"] or tank.hp < main._scn["tank_hp"]
		# An attack order breaks a new truce.
		G.Truce.start(60.0)
		var t2 = main.spawn_unit("trooper", G.ENEMY, tank.position + Vector3(10.0, 0.0, 0.0))
		G.issue(G.PLAYER, {"type": "attack", "units": [tank], "target": t2})
		main._scn["broke"] = not G.Truce.active and G.Truce.breaker == G.PLAYER
		var ok: bool = main._scn["seeds_differ"] and main._scn["quiet"] and main._scn["moved"] and main._scn["ied_hit"] and main._scn["ended"] and main._scn["resumed"] and main._scn["broke"]
		print("TRUCE %s seeds_differ=%s quiet=%s moved=%s ied_hit=%s ended=%s resumed=%s broke_by_order=%s" % ["PASS" if ok else "FAIL",
			main._scn["seeds_differ"], main._scn["quiet"], main._scn["moved"], main._scn["ied_hit"], main._scn["ended"], main._scn["resumed"], main._scn["broke"]])
		G.Truce.force = false
		main.get_tree().quit()
