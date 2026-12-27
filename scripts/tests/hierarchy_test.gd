# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=hierarchy. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=hierarchy: 4 troopers join one squad, Hold a point, stay near it for 20 s;
## a direct move order takes one of them out of the squad and the other three keep holding.
func tick(_delta: float) -> void:
	if main._sq.is_empty():
		# Start with no player squads, so the 4 test troopers form one fresh squad.
		G.squads[G.PLAYER] = []
		for u in G.units:
			if u.team == G.PLAYER:
				u.squad = null
				u.cmd_stop()
				if u.weapon != "":
					u.alive = false   # nobody loose who would join the squad by himself (stragglers.gd)
		var pt := Vector3(40.0, 0.0, 153.0)
		var us: Array = []
		for i in 4:
			us.append(main.spawn_unit("trooper", G.PLAYER, Vector3(18.0, 0.0, 150.0 + i * 2.0)))
		var sq = us[0].squad
		var same: bool = sq != null and us.all(func(m): return m.squad == sq)
		if sq != null:
			sq.hold(pt)
		main._sq = {"us": us, "sq": sq, "pt": pt, "t0": main.test_t, "phase": 0, "same": same}
		print("HIERARCHY start squad=%s members=%d leader=%s same_squad=%s" % [sq.name if sq != null else "none", sq.members.size() if sq != null else 0, str(sq.leader.position) if sq != null and sq.leader != null else "none", same])
		return
	var us: Array = main._sq["us"]
	var sq = main._sq["sq"]
	if sq == null:
		print("HIERARCHY FAIL no squad")
		main.end_test()
		return
	var pt: Vector3 = main._sq["pt"]
	if main._sq["phase"] == 0:
		if main.test_t - main._sq["t0"] < 20.0:
			return
		var living: Array = sq.living()
		var inside := true
		for m in living:
			if Vector3(m.position.x, 0.0, m.position.z).distance_to(Vector3(pt.x, 0.0, pt.z)) > sq.HOLD_RADIUS + 3.0:
				inside = false
		var held: bool = inside and living.size() == 4
		print("HIERARCHY hold %s alive=%d inside=%s" % ["PASS" if held else "FAIL", living.size(), inside])
		main._sq["held"] = held
		main._sq["phase"] = 1
		main._sq["t1"] = main.test_t
		var man: int = 1 if us[0] == sq.leader else 0   # not the commander: an order to him moves the whole squad
		main._sq["man"] = man
		G.issue(G.PLAYER, {"type": "move", "units": [us[man]], "pos": pt + Vector3(0.0, 0.0, 20.0)})
		return
	if main.test_t - main._sq["t1"] < 1.0:
		return
	var released: bool = us[main._sq["man"]].squad == null and not sq.members.has(us[main._sq["man"]]) and sq.members.size() == 3
	var ok: bool = main._sq["held"] and released and sq.holding
	print("HIERARCHY %s held=%s released=%s members=%d" % ["PASS" if ok else "FAIL", main._sq["held"], released, sq.members.size()])
	main.end_test()
