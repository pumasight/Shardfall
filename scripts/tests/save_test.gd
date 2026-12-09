# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=save. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #59 SHARDFALL_TEST=save: capture the scalar state, write it, scramble the game, read the file back,
## apply it, and capture again. The two captures must be equal; a file with a wrong version must be refused.
func tick(_delta: float) -> void:
	var SG = preload("res://scripts/savegame.gd")
	SG.dir = "user://save_test/"
	G.time = 321.5
	G.money = [1234, 567]
	G.bunker_used[0][1] = true
	G.spy_used[1] = true
	G.Truce.count = 2
	G.Breakthrough.history = [1, 0]
	G.Breakthrough.slot[0] = {"kind": "mortar", "end": 400.0, "mult": 0.8, "built": 1, "told": true}
	main.ai.intel = 14
	var tank = main.spawn_unit("tank", G.PLAYER, Vector3(40.0, 0.0, 150.0))
	tank.position = Vector3(40.0, 0.0, 150.0)
	tank.hp = 77.0
	G.crystals[0].amount = 123.0
	G.explored.fill(-1.0)
	G.explored[100] = 42.0
	G.ieds.clear()
	var w0 = preload("res://scripts/wreck.gd").make(null, 55.0, Vector3(70.0, 0.0, 70.0))
	w0._life = 99.0
	var ied0 = G.IedScript.new()   # planted directly: place_ied has cost and building rules
	ied0.setup(G.PLAYER, Vector3(80.0, 0.0, 80.0))
	G.world.add_child(ied0)
	G.ieds.append(ied0)
	var n_ied := G.ieds.size()
	var n_wreck: int = G.crystals.filter(func(c): return c.is_wreck).size()
	var n_units := G.units.size()
	var n_bld := G.buildings.size()
	var d1: Dictionary = SG.capture(main)
	var ok := {"write": SG.write(d1, "t1")}
	G.time = 5.0
	G.money = [0, 0]
	G.bunker_used = [[false, false, false], [false, false, false]]
	G.spy_used = [false, false]
	G.Truce.count = 0
	G.Truce.next_start = 1.0
	G.Breakthrough.history = []
	G.Breakthrough.slot = [{}, {}]
	main.ai.intel = 3
	main.spawn_unit("tank", G.PLAYER, Vector3(60.0, 0.0, 150.0))   # extra unit that the load must remove
	G.buildings[0].hp = 1.0
	var loaded: Dictionary = SG.read("t1")
	ok["read"] = not loaded.is_empty()
	SG.apply(loaded, main)
	ok["equal"] = SG.capture(main) == d1
	ok["values"] = is_equal_approx(G.time, 321.5) and G.money == [1234, 567] and G.bunker_used[0][1] and G.spy_used[1] and main.ai.intel == 14 and G.Breakthrough.slot[0].get("kind") == "mortar"
	var back = null
	for u in G.units:
		if u.kind == "tank" and absf(u.hp - 77.0) < 0.01:
			back = u
	ok["units"] = G.units.size() == n_units and back != null and back.position.distance_to(Vector3(40.0, 0.0, 150.0)) < 0.01
	ok["buildings"] = G.buildings.size() == n_bld and G.buildings[0].hp > 1.5
	ok["explored"] = G.explored.size() == G.XC * G.XC and G.explored[100] == 42.0 and G.explored[101] == -1.0
	var wl: Array = G.crystals.filter(func(c): return c.is_wreck)
	ok["wrecks"] = wl.size() == n_wreck and absf(wl[-1].amount - 55.0) < 0.01 and absf(wl[-1]._life - 99.0) < 0.01
	ok["ieds"] = G.ieds.size() == n_ied
	ok["crystal"] = absf(G.crystals[0].amount - 123.0) < 0.01
	var bad: Dictionary = d1.duplicate()
	bad["version"] = 999
	SG.write(bad, "t2")
	ok["old_version_refused"] = SG.read("t2").is_empty()
	ok["missing_refused"] = SG.read("nope").is_empty()
	var all := true
	for k in ok:
		all = all and ok[k]
	print("SAVE %s %s" % ["PASS" if all else "FAIL", ok])
	main.get_tree().quit()
