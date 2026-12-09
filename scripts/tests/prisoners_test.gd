# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=prisoners. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=prisoners (#90 slice 1): the surrender rules as pure checks, then a live squad of three
## hurt troopers with eight enemies close by and no friends: it gives up (roll 0), drops its weapons, leaves
## the squad and is ignored by armed foes. A Bold squad with a roll of 0.5 holds on.
func tick(_delta: float) -> void:
	var P = preload("res://scripts/prisoners.gd")
	var ok := {}
	P.reset()
	ok["room_limits"] = P.room(3, 2) == 1 and P.room(3, 5) == 0
	ok["hq_holds_three"] = P.HOLD_CAPACITY.get("hq", 0) == 3
	ok["rule_outnumbered"] = P.can_surrender(3, 6, 0.2, 0) and not P.can_surrender(3, 5, 0.2, 0)
	ok["rule_hurt"] = not P.can_surrender(3, 8, 0.6, 0)
	ok["rule_help_near"] = not P.can_surrender(3, 8, 0.2, 2)
	ok["roll_cautious"] = P.surrenders(0, 0.2) and not P.surrenders(0, 0.5)
	ok["roll_bold_rare"] = not P.surrenders(2, 0.1) and P.surrenders(2, 0.01)
	ok["spy_bomber_never"] = not P.kind_may_surrender("spy") and not P.kind_may_surrender("bomber")
	# Job change #90 slice 3: treatment policy. Fair is the default; Good costs more upkeep and makes the other side give up more easily.
	ok["policy_default_fair"] = P.policy == ["fair", "fair"] and not P.set_policy(G.PLAYER, "nope")
	ok["policy_set"] = P.set_policy(G.PLAYER, "good") and is_equal_approx(P.surrender_scale(G.PLAYER), 1.4) and is_equal_approx(P.upkeep_scale(G.PLAYER), 1.6)
	P.held = [3, 0]
	P.upkeep_owed = [0.0, 0.0]
	ok["policy_upkeep_good"] = P.upkeep_tick(G.PLAYER, 20.0) == 9   # 3 x 0.1 x 1.6 x 20 = 9.6, whole credits
	P.upkeep_owed = [0.0, 0.0]
	P.set_policy(G.PLAYER, "poor")
	ok["policy_upkeep_poor"] = P.upkeep_tick(G.PLAYER, 20.0) == 3   # 3 x 0.1 x 0.5 x 20 = 3.0
	ok["policy_surrender_scale"] = P.surrenders(0, 0.3) and not P.surrenders(0, 0.3, P.surrender_scale(G.PLAYER)) and P.surrenders(0, 0.3, 1.4)
	# Slice 3b: the key cycles poor -> fair -> good -> poor and the note names the trade-off.
	P.reset()
	ok["policy_cycle"] = P.cycle_policy(G.PLAYER) == "good" and P.cycle_policy(G.PLAYER) == "poor" and P.cycle_policy(G.PLAYER) == "fair"
	ok["policy_note"] = P.policy_note("good").contains("surrender more easily") and P.policy_note("poor").contains("fight harder")
	P.reset()
	var mine: Array = []
	for i in 3:
		var u = main.spawn_unit("trooper", G.PLAYER, Vector3(float(i) * 2.0, 0.0, 0.0))
		u.hp = u.max_hp * 0.2
		mine.append(u)
	var foes: Array = []
	for i in 8:
		foes.append(main.spawn_unit("trooper", 1 - G.PLAYER, Vector3(float(i) * 2.0, 0.0, 6.0)))
	var sq = G.SquadScript.new(G.PLAYER, "Ptest")
	for u in mine:
		sq.add(u)
	sq.authority = 0
	ok["squad_gives_up"] = sq._check_surrender(8, Vector3(8.0, 0.0, 6.0), 0.0)
	ok["units_surrendered"] = mine.all(func(u): return u.surrendered and u.weapon == "" and u.squad == null)
	ok["squad_empty"] = sq.members.is_empty()
	# Held prisoners leave the map (alive = false, not a death). The rest, if the Command Center is full, stay alive.
	var held_n := mini(G.prisoner_capacity(G.PLAYER), 3)
	var on_map: Array = mine.filter(func(u): return G.units.has(u))
	ok["held_matches_capacity"] = P.held[G.PLAYER] == held_n and on_map.size() == 3 - held_n
	ok["still_alive"] = on_map.all(func(u): return u.alive)
	ok["held_not_dead"] = mine.filter(func(u): return not G.units.has(u)).all(func(u): return not u.alive and not u.visible)
	# Slice 2b: the Command Center info box shows the held count, capacity and upkeep per minute.
	var hq = G.buildings.filter(func(b): return b.team == G.PLAYER and b.kind == "hq")[0]
	var info_txt: String = G.Info.text_for(hq)
	ok["info_line"] = info_txt.contains("Prisoners held: %d of 3" % held_n) and info_txt.contains("credits/min")
	# Upkeep: 3 held prisoners for 10 s cost 3 credits (1 per prisoner per 10 s), fractions are kept.
	P.held = [3, 0]
	P.upkeep_owed = [0.0, 0.0]
	ok["upkeep_rate"] = P.upkeep_tick(G.PLAYER, 10.0) == 3 and P.upkeep_tick(G.PLAYER, 5.0) == 1
	P.reset()
	ok["armed_foes_ignore"] = foes[0]._nearest_armed_foe(30.0) == null
	var bold: Array = []
	for i in 3:
		var u = main.spawn_unit("trooper", G.PLAYER, Vector3(float(i) * 2.0, 0.0, -60.0))
		u.hp = u.max_hp * 0.2
		bold.append(u)
	var sq2 = G.SquadScript.new(G.PLAYER, "Btest")
	for u in bold:
		sq2.add(u)
	sq2.authority = 2
	ok["bold_holds"] = not sq2._check_surrender(8, Vector3(8.0, 0.0, 6.0), 0.5)
	ok["bold_keeps_units"] = sq2.members.size() == 3 and not bold[0].surrendered
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	for u in mine + foes + bold:
		G.units.erase(u)
		u.queue_free()
	print("PRISONERS %s %s" % ["PASS" if good else "FAIL", ok])
	main.get_tree().quit()
