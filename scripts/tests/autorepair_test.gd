# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=autorepair. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #77 test: an idle damaged tank drives to the War Factory and goes back; a trooper under
## fire stays put; a quiet HQ mends itself for credits; a hit HQ does not.
func tick(_delta: float) -> void:
	if main._ar.is_empty():
		G.Features._snap["states"]["officers_lead"] = "off"   # one lone unit: no officer may take it on guard duty
		G.Features._snap["states"]["hill_garrison"] = "off"   # a garrisoning trooper would walk away from its spot
		G.Features._snap["states"]["mixed_companies"] = "off"   # so would a trooper escorting the tank (#181)
		var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
		if hq == null:
			print("AUTOREPAIR FAIL no HQ")
			main.end_test()
			return
		# A skirmish test start has no War Factory yet: place one instantly near the HQ.
		var fs: Vector2i = G.BUILDINGS["factory"]["size"]
		for off in [Vector2i(-9, 0), Vector2i(9, 0), Vector2i(0, -9), Vector2i(0, 9), Vector2i(-12, 4)]:
			var c: Vector2i = hq.cell0 + off
			if G.area_free(c - Vector2i.ONE, fs + Vector2i(2, 2)):
				main.spawn_building("factory", G.PLAYER, c, true)
				break
		var f = G.nearest_building(G.PLAYER, "factory", Vector3.ZERO)
		if f == null:
			print("AUTOREPAIR FAIL no factory")
			main.end_test()
			return
		G.money[G.PLAYER] = 5000
		var tank = main.spawn_unit("tank", G.PLAYER, f.position + Vector3(14.0, 0.0, 0.0))
		var tr = main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(8.0, 0.0, 6.0))
		tank.hp = tank.max_hp * 0.5
		tr.hp = tr.max_hp * 0.5
		hq.hp = hq.max_hp * 0.6
		hq.hit_quiet = 0.0
		main._ar = {"tank": tank, "tr": tr, "hq": hq, "f": f, "p0": tank.position, "tp0": tr.position,
			"hq0": hq.hp, "ph": 0, "t0": main.test_t}
		return
	var t: float = main.test_t - main._ar["t0"]
	var tank = main._ar["tank"]
	var tr = main._ar["tr"]
	var hq = main._ar["hq"]
	var f = main._ar["f"]
	if is_instance_valid(tr) and tr.alive:
		tr.hurt_t = 3.0   # keeps the trooper "under fire" for the whole test
	if main._ar["ph"] == 0 and t > 8.0:
		main._ar["near"] = tank.position.distance_to(f.position) <= 12.0
		main._ar["tr_still"] = tr.position.distance_to(main._ar["tp0"]) < 2.0
		main._ar["ph"] = 1
	elif main._ar["ph"] == 1 and t > 60.0:
		var healed: bool = tank.hp >= tank.max_hp * 0.98
		var back: bool = tank.position.distance_to(main._ar["p0"]) <= 4.0
		main._ar["tank_ok"] = healed and back
		main._ar["tank_hp"] = snappedf(tank.hp / tank.max_hp, 0.01)
		main._ar["hq_mended"] = hq.hp > main._ar["hq0"] + 1.0
		hq.hp = hq.max_hp * 0.5
		hq.hit_quiet = 10.0   # a hit just happened: the HQ must NOT mend
		main._ar["hq_b"] = hq.hp
		main._ar["ph"] = 2
	elif main._ar["ph"] == 2 and t > 66.0:
		main._ar["hit_ok"] = hq.hp <= main._ar["hq_b"] + 0.5
		var ok: bool = main._ar["near"] and main._ar["tank_ok"] and main._ar["tr_still"] and main._ar["hq_mended"] and main._ar["hit_ok"]
		print("AUTOREPAIR %s near_factory=%s tank_back_healed=%s(hp %.2f) trooper_stayed=%s hq_quiet_mended=%s hq_hit_no_mend=%s" % [
			"PASS" if ok else "FAIL", main._ar["near"], main._ar["tank_ok"], main._ar["tank_hp"], main._ar["tr_still"],
			main._ar["hq_mended"], main._ar["hit_ok"]])
		main.end_test()
