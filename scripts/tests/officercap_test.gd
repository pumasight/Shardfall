# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officercap: every fighter has an officer: each squad comes with one, up to ten a side; then men wait.
extends "res://scripts/tests/test_base.gd"


func _recruit(i: int):
	var u = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0 + (i % 10) * 2.0, 0.0, 20.0 + (i / 10) * 2.0))
	if u.squad == null:
		G.join_squad(u)
	return u


func _officers() -> int:
	return G.squads[G.PLAYER].filter(func(q): return not q.living().is_empty()).size()


func tick(_delta: float) -> void:
	for u in G.units_of(G.PLAYER):
		u.team = G.ENEMY
	G.squads[G.PLAYER] = []
	var all: Array = []
	for i in 30:   # seven men a squad, nobody has fought yet
		all.append(_recruit(i))
	var led: bool = _officers() == 5 and all.all(func(u): return u.squad != null)
	var tank = main.spawn_unit("tank", G.PLAYER, Vector3(20.0, 0.0, 40.0))
	if tank.squad == null:
		G.join_squad(tank)
	var tank_led: bool = tank.squad != null and _officers() == 6
	for i in 120:
		all.append(_recruit(30 + i))
	var capped: bool = _officers() == G.SquadScript.MAX_OFFICERS and all[-1].squad == null
	for m in all[0].squad.living():   # a whole squad falls: a waiting man takes its place, still ten
		m.alive = false
	G.join_squad(all[-1])
	var refilled: bool = all[-1].squad != null and _officers() == G.SquadScript.MAX_OFFICERS
	print("officercap: led %s tank %s capped %s refilled %s (%d)" % [led, tank_led, capped, refilled, _officers()])
	print("officercap: PASS" if led and tank_led and capped and refilled else "officercap: FAIL")
	main.end_test()
