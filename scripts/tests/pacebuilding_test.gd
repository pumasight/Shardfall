# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=pacebuilding: a squad marching to defend a building arrives and stops pacing, without script errors.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var a = main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(8.0, 0.0, 8.0))
	G.join_squad(a)
	var sq = a.squad
	sq.objective = {"kind": "building", "target": hq, "label": "defending"}
	sq.paced = true
	a.position = hq.position + Vector3(2.0, 0.0, 2.0)   # has arrived
	preload("res://scripts/leader_goals.gd").check(sq, 0.25)
	var arrived: bool = not sq.paced
	main.selected = [hq]
	preload("res://scripts/squad_attack.gd")._answered_now(sq)
	print("pacebuilding: arrived %s" % arrived)
	print("pacebuilding: PASS" if arrived else "pacebuilding: FAIL")
	main.end_test()
