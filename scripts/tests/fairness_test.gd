# Shardfall - GPL-3.0-or-later
extends "res://scripts/tests/test_base.gd"
## SHARDFALL_TEST=fairness SHARDFALL_LEVEL=n (#205): prints what each side has at second 0, 120 (guard check, before the first wave), minute 3, 6, 10 (buildings, units,
## money, crystal earned) with no player input, so the enemy's scripted base can be compared with the player's start.
## Also checks the harvester guards: by 120 s armed idle units must be guarding harvesters (not all standing at
## the base) and the base must still keep MIN_HOME. FAIL_ON_GUARD=0 only prints the numbers (audit runs).
const EnemyPlansS = preload("res://scripts/enemy_plans.gd")
var MARKS := [0.0, 120.0, 180.0, 360.0, 600.0]
var _next := 0
var inited := false
var _last_earn := [0, 0]
var _guard_res := {}


func _kinds(team: int) -> String:
	var b := {}
	for x in G.buildings:
		if x.team == team and x.alive and x.kind != "bridge":
			b[x.kind] = int(b.get(x.kind, 0)) + 1
	var u := {}
	for x in G.units:
		if x.team == team and x.alive:
			u[x.kind] = int(u.get(x.kind, 0)) + 1
	return "B%s U%s $%d earned=%d" % [str(b), str(u), G.money[team], G.earned[team]]


func guard_split(team: int) -> Dictionary:
	var hq = G.nearest_building(team, "hq", Vector3.ZERO)
	var r := {"armed": 0, "harv_guard": 0, "home": 0, "squad_home": 0, "harvs": 0}
	if hq == null:
		return r
	for u in G.units:
		if u.team != team or not u.alive:
			continue
		if u.kind == "harvester":
			r["harvs"] += 1
		elif u.weapon != "" and u.can_guard():
			r["armed"] += 1
			if u.guard_of != null and u.guard_of.kind == "harvester":
				r["harv_guard"] += 1
			elif u.position.distance_to(hq.position) <= G.HarvGuard.HOME_RADIUS:
				r["home"] += 1
			if u.squad != null and u.squad.objective.get("kind", "") == "home":
				r["squad_home"] += 1
	return r


func tick(_delta: float) -> void:
	if not inited:
		inited = true
		G.seed_game(1)
		G.sim_speed = 8.0
		if OS.get_environment("GIVE_ARMY") == "1":   # a normal mid-game army, idle at the base
			var hq = G.nearest_building(0, "hq", Vector3.ZERO)
			for i in 8:
				main.spawn_unit("trooper", 0, hq.position + Vector3(-8.0 + i * 2.0, 0.0, 10.0))
			for i in 2:
				main.spawn_unit("tank", 0, hq.position + Vector3(-4.0 + i * 4.0, 0.0, 16.0))
	if _next < MARKS.size() and G.time >= MARKS[_next]:
		var id := int(main.level.get("id", 0))
		print("FAIRNESS m=%d t=%d PLAYER %s" % [id, int(G.time), _kinds(0)])
		print("FAIRNESS m=%d t=%d ENEMY  %s" % [id, int(G.time), _kinds(1)])
		print("FAIRNESS m=%d t=%d income/min P=%d E=%d guards=%s" % [id, int(G.time), (G.earned[0] - _last_earn[0]), (G.earned[1] - _last_earn[1]), str(guard_split(0))])
		_last_earn = [G.earned[0], G.earned[1]]
		if MARKS[_next] == 120.0 and OS.get_environment("GUARD_DEBUG") == "1":
			for u in G.units:
				if u.team == 0 and u.alive and u.weapon != "" and u.kind != "harvester":
					var sq = u.squad
					print("  DBG %s ord=%s guard=%s hp=%d/%d lastord=%.0f ret=%s fixing=%s hold=%s sq=%s" % [u.kind, u.order, u.guard_of != null, u.hp, u.max_hp, G.time - u.last_order_t, u.retreating, u.auto_fixing, u.hold_ground, "none" if sq == null else "role=%s obj=%s lock=%s holding=%s defb=%s" % [sq.role, sq.objective.get("kind", ""), sq.locked, sq.holding, sq.defend_b != null]])
		if MARKS[_next] == 120.0:
			_guard_res = guard_split(0)
		_next += 1
	if _next < MARKS.size() and not G.game_over:
		return
	var ok := true
	if OS.get_environment("FAIL_ON_GUARD") != "0" and _guard_res.get("harvs", 0) > 0 and _guard_res.get("armed", 0) >= G.HarvGuard.MIN_HOME + 3:
		ok = _guard_res["harv_guard"] >= 2 and _guard_res["home"] >= G.HarvGuard.MIN_HOME
	var id := int(main.level.get("id", 0))
	var fair: bool = G.FAIR_AI and G.FAIR_UNITS and G.FAIR_TURRETS   # no omniscient AI in normal play
	var brief_ok: bool = id < 2 or id > 9 or main.level.get("start", {}).is_empty() or EnemyPlansS.start_text(main.level, 1) != ""
	ok = ok and fair and brief_ok
	print("FAIRNESS %s fair_flags=%s briefing_line=%s guards@120=%s" % ["PASS" if ok else "FAIL", fair, brief_ok, str(_guard_res)])
	main.end_test(0 if ok else 1)
