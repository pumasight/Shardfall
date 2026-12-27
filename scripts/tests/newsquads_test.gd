# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=newsquads (Tim's playtest 2026-12-27): men made one after another fill up the last squad before a new
# officer comes, also when the rally point is out front, where a squad counts as a forward one.
extends "res://scripts/tests/test_base.gd"

var n := 0
var made := 0
var next := 2   # tick of the next man
var hq: Vector3


## A rally point out front (Tim had his on the hill): far enough to count as a forward post.
func _rally() -> Vector3:
	if made <= 7:
		return hq + Vector3(12.0, 0.0, 10.0)
	var to: Vector3 = (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - hq).normalized() * (G.Reinforce.FORWARD_DIST + 6.0)
	return G.cell_center(G.nearest_open(G.cell_of(hq + to)))


func tick(_delta: float) -> void:
	n += 1
	if n == 1:
		hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
		for u in G.units_of(G.PLAYER) + G.units_of(G.ENEMY):
			if u.weapon != "":
				u.alive = false
		G.squads[G.PLAYER] = []
	if n >= next and made < 21:   # the first squad quickly, then one every 14 s: he has arrived before the next is made, like a barracks
		made += 1
		next = n + (60 if made < 7 else 840)
		main.spawn_unit("trooper", G.PLAYER, hq + Vector3(8.0, 0.0, 6.0), _rally())
	if n < 60 * 7 + 840 * 14 + 300:
		return
	var sizes: Array = G.squads[G.PLAYER].map(func(q): return q.living().size()).filter(func(s): return s > 0)
	var where: Array = G.squads[G.PLAYER].map(func(q): return [q.role, q.auto_job, roundi(q._centre().distance_to(hq)), G.level_at(q._centre()), G.Reinforce.is_forward(q, hq)])
	print("newsquads: %d men, squads %s %s" % [made, sizes, where])
	var names := {}
	var last := {}
	for i in G.SquadScript.OFFICER_FIRST.size() * G.SquadScript.OFFICER_SURNAME.size():
		names[G.SquadScript.officer_name(i)] = true
		if i < 5:
			last[G.SquadScript.officer_name(i).get_slice(" ", 1)] = true
	var names_ok: bool = names.size() == G.SquadScript.OFFICER_FIRST.size() * G.SquadScript.OFFICER_SURNAME.size() and last.size() >= 4
	print("newsquads: names %s %s" % [names_ok, last.keys()])
	print("newsquads: PASS" if sizes.size() <= 3 and names_ok else "newsquads: FAIL")
	main.end_test()
