# Shardfall - GPL-3.0-or-later
extends "res://scripts/tests/test_base.gd"
## SHARDFALL_TEST=enemyforce SHARDFALL_LEVEL=n (#186): prints the enemy's start force and what it has after 300 game
## seconds with no player input, then PASS/FAIL. FAIL if a mission 5+ enemy starts below the minimum (EnemyPlans),
## if the enemy never trains anything beyond its start, or its harvester is stuck far from its bank/crystals.
const Levels = preload("res://scripts/levels.gd")
const EnemyPlans = preload("res://scripts/enemy_plans.gd")
var RUN_SECONDS := float(OS.get_environment("ENEMYFORCE_SECONDS")) if OS.get_environment("ENEMYFORCE_SECONDS") != "" else 120.0
var inited := false
var start := {}
var start_hv_pos := []
var start_bridges := 0


func _setup() -> void:
	inited = true
	G.seed_game(1)
	G.sim_speed = 8.0
	start = _count()
	start_bridges = G.bridges.size()
	for u in G.units:
		if u.team == 1 and u.kind == "harvester":
			start_hv_pos.append(u.position)


func _count() -> Dictionary:
	var f := {"buildings": 0, "power": 0, "factory": 0, "defence": 0, "units": 0, "harv": 0, "armed": 0}
	for b in G.buildings:
		if b.team != 1 or b.kind == "bridge" or not b.alive:
			continue
		f["buildings"] += 1
		if b.kind == "power":
			f["power"] += 1
		if b.kind == "factory":
			f["factory"] += 1
		if b.kind in EnemyPlans.DEFENCE:
			f["defence"] += 1
	for u in G.units:
		if u.team == 1 and u.alive:
			f["units"] += 1
			if u.kind == "harvester":
				f["harv"] += 1
			elif u.weapon != "":
				f["armed"] += 1
	return f


var _trace_t := 0.0


func tick(_delta: float) -> void:
	if not inited:
		_setup()
	if OS.get_environment("ENEMYFORCE_TRACE") == "1" and G.time >= _trace_t:
		_trace_t = G.time + 20.0
		for u in G.units:
			if u.team == 1 and u.kind == "harvester":
				print("TRACE t=%d harv %s state=%s cargo=%.0f earned=%d crystal=%s" % [G.time, str(u.position), u.hstate, u.cargo, G.earned[1], str(u.crystal.position) if u.crystal != null and is_instance_valid(u.crystal) else "none"])
	if G.time < RUN_SECONDS and not G.game_over:
		return
	var id := int(main.level.get("id", 0))
	var end := _count()
	var problems: Array = []
	if not EnemyPlans.meets_minimum(id, start):
		problems.append("mission %d enemy starts too small %s" % [id, str(start)])
	if id >= 2 and id < 101 and end["units"] + end["buildings"] <= start["units"] + start["buildings"] and G.earned[1] <= 0 and not G.game_over:   # #205: the old growth was a free bunker; a working harvester counts
		problems.append("the enemy did not grow in %ds" % int(G.time))
	if start["harv"] > 0 and end["harv"] == 0 and not G.game_over:
		problems.append("the enemy lost its harvester and never replaced it")
	if start_bridges > 0 and G.bridges.is_empty() and not G.game_over:
		problems.append("the bridge was shot down by idle enemy guns")
	var moved := 0.0
	for u in G.units:
		if u.team == 1 and u.kind == "harvester" and start_hv_pos.size() > 0:
			moved = maxf(moved, u.position.distance_to(start_hv_pos[0]))
	if start["harv"] > 0 and moved < 4.0 and not G.game_over and G.earned[1] <= 0:
		problems.append("the enemy harvester never moved (stuck?)")
	var hv: Array = []
	for u in G.units:
		if u.team == 1 and u.kind == "harvester":
			hv.append("(%d,%d)" % [int(u.position.x), int(u.position.z)])
	print("ENEMYFORCE level=%d map=%s start=%s end=%s t=%d earned1=%d moved=%.0f money1=%d harv_at=%s" % [id, Levels.map_of(main.level), str(start), str(end), int(G.time), G.earned[1], moved, G.money[1], str(hv)])
	print("ENEMYFORCE %s %s" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems)])
	main.end_test(0)
