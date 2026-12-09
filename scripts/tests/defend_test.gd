# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=defend. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._df.is_empty():
		var target = null
		for b in G.buildings:
			if b.team == G.PLAYER and b.alive:
				target = b
				break
		if target == null:
			print("DEFEND FAIL no player building")
			main.get_tree().quit()
			return
		var us: Array = []
		for i in 3:
			us.append(main.spawn_unit("trooper", G.PLAYER, target.position + Vector3(3.0 + i, 0.0, 3.0)))
		var sq = us[0].squad
		if sq == null:
			print("DEFEND FAIL no squad")
			main.get_tree().quit()
			return
		sq.defend(target)
		main._df = {"b": target, "sq": sq, "t0": main.test_t, "phase": 0, "fought": false}
		return
	var sq = main._df["sq"]
	var b = main._df["b"]
	if main._df["phase"] == 0:
		if main.test_t - main._df["t0"] < 3.0:
			return
		var held: bool = sq.holding and sq.defend_b == b
		print("DEFEND hold %s holding=%s defend=%s" % ["PASS" if held else "FAIL", sq.holding, sq.defend_b == b])
		main._df["held"] = held
		# Enemy trooper just outside the building's defend range, then hit the building.
		var foe = main.spawn_unit("trooper", G.ENEMY, b.position + Vector3(16.0, 0.0, 0.0))
		main._df["foe"] = foe
		b.take_damage(20.0, "rifle", foe)
		main._df["phase"] = 1
		main._df["t1"] = main.test_t
		return
	if main._df["phase"] == 1:
		if sq.holding == false and sq.defend_b == b:
			main._df["fought"] = true
		if main.test_t - main._df["t1"] < 15.0:
			return
		var foe = main._df["foe"]
		var killed: bool = not is_instance_valid(foe) or not foe.alive
		var ok: bool = main._df["held"] and (main._df["fought"] or killed)
		print("DEFEND react %s fought=%s foe_dead=%s rehold=%s" % ["PASS" if ok else "FAIL", main._df["fought"], killed, sq.holding])
		main.get_tree().quit()
