# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officercap: two officers to start; later ones are promoted veterans; never more than ten a side.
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
	for i in 30:
		all.append(_recruit(i))
	var start: bool = _officers() == 2 and all[-1].squad == null   # no veteran yet
	var vet = all[1]   # a man of the first squad, not its leader
	if vet.squad.leader == vet:
		vet = all[2]
	vet.battles = G.SquadScript.PROMOTE_BATTLES
	G.join_squad(all[-1])
	var promoted: bool = _officers() == 3 and vet.squad.leader == vet and vet.squad.living().size() >= 4
	for i in 120:
		for u in all:
			u.battles = G.SquadScript.PROMOTE_BATTLES
		all.append(_recruit(30 + i))
	var capped: bool = _officers() == G.SquadScript.MAX_OFFICERS
	print("officercap: start %s promoted %s capped %s (%d)" % [start, promoted, capped, _officers()])
	print("officercap: PASS" if start and promoted and capped else "officercap: FAIL")
	main.end_test()
