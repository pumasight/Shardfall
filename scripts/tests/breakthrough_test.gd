# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=breakthrough. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=breakthrough (Job change #52): a tech-locked unit cannot be trained before its time; a breakthrough opens it
## for ONE side only (player case and enemy case), cheaper, capped at 4; after the window it is locked again but built units
## stay; the same side never gets three in a row; rolls never pick a non-listed kind (no superweapon); two seeds differ.
func tick(_delta: float) -> void:
	var B = G.Breakthrough
	var P: int = G.PLAYER
	var E: int = G.ENEMY
	if main._scn.is_empty():
		B.force = true
		B.reset(1)
		B.next_start = INF
		var ok := {}
		G.time = 10.0
		if G.count_buildings(P, "barracks") == 0:
			main.spawn_building("barracks", P, Vector2i(30, 75), true)
		if G.count_buildings(P, "factory") == 0:
			main.spawn_building("factory", P, Vector2i(40, 75), true)
		for t in [P, E]:
			for k in ["sniper", "mortar"]:
				var need: String = G.UNITS[k]["from"]
				if G.count_buildings(t, need) == 0:
					print("BREAKTHROUGH note: team %d has no %s (test setup)" % [t, need])
		ok["locked_before"] = not G.can_train(P, "sniper") and not G.can_train(E, "sniper")
		B.start(P, "sniper", 200.0)
		ok["player_open"] = G.can_train(P, "sniper")
		ok["enemy_still_locked"] = not G.can_train(E, "sniper")
		var base_cost: int = G.UNITS["sniper"]["cost"]
		var cost: int = G.unit_cost(P, "sniper")
		ok["cheaper"] = cost < base_cost and cost >= int(base_cost * 0.7)
		G.money[P] = 10000
		var n := 0
		for i in 6:
			if G.queue_unit(P, "sniper"):
				n += 1
		ok["cap_4"] = n == B.MAX_BUILT
		B.start(E, "mortar", 200.0)
		ok["enemy_open"] = G.can_train(E, "mortar")
		ok["player_mortar_locked"] = not G.can_train(P, "mortar")
		G.time = B.slot[P]["end"] + 1.0
		B.tick(0.1)
		ok["closed_after"] = not G.can_train(P, "sniper") and not B.active(P)
		ok["queued_stay"] = G.queues[P]["barracks"].count("sniper") == n
		ok["unlocked_by_time"] = G.can_train(P, "sniper") == false
		G.time = 600.0
		ok["time_unlocks"] = G.can_train(P, "sniper") == (G.count_buildings(P, "barracks") > 0)
		G.time = 10.0
		B.slot = [{}, {}]
		# never the same side three times in a row
		var streak_ok := true
		for i in 20:
			B.slot = [{}, {}]
			B.history = [E, E]
			B.start(-1, "lure", 10.0)
			if B.history[B.history.size() - 1] == E:
				streak_ok = false
		ok["no_three_in_row"] = streak_ok
		# rolls stay inside the list (no superweapon) and two seeds differ
		var in_list := true
		var seq1: Array = []
		var seq2: Array = []
		B.reset(1)
		for i in 12:
			var k: String = B._roll_kind()
			seq1.append(k)
			if not B.TECH_MIN.has(k):
				in_list = false
		B.reset(2)
		for i in 12:
			seq2.append(B._roll_kind())
		ok["roll_in_list"] = in_list and not B.TECH_MIN.has("superweapon")
		ok["seeds_differ"] = seq1 != seq2
		B.slot = [{}, {}]
		B.history = []
		B.next_start = INF
		# let the enemy AI use a window for a few seconds
		B.start(E, "mortar", 200.0)
		main._scn = {"ok": ok, "t0": G.time}
		return
	var dt: float = G.time - main._scn["t0"]
	if dt >= 25.0:
		var ok2: Dictionary = main._scn["ok"]
		var seen := 0
		for u in G.units:
			if u.team == E and u.kind == "mortar":
				seen += 1
		seen += G.queues[E]["factory"].count("mortar")
		var ai_note: bool = seen > 0
		var good := true
		for k in ok2:
			if not ok2[k]:
				good = false
		print("BREAKTHROUGH %s %s ai_uses_it=%s (informational)" % ["PASS" if good else "FAIL", ok2, ai_note])
		B.force = false
		B.reset()
		main.get_tree().quit()
