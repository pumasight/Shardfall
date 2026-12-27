# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=pointman (Tim's playtest 2026-12-27): the alarm calls a squad after raiders who ran off to an ambush. Only
# one soldier, not the officer, goes to look; when he is hit they all come back. Without the rule most of them die there.
extends "res://scripts/tests/test_base.gd"

var n := 0
var hq: Vector3
var way: Vector3
var sq
var trap := []
var far_men := 0       # most of our men far out at the same moment
var far_lead := 0.0
var looked := false
var hit := false
var why := ""       # what ended the first look
var man_was_lead := false


func _at(d: float) -> Vector3:
	return G.cell_center(G.nearest_open(G.cell_of(hq + way * d)))


func _out(m) -> float:
	return G.nearest_building(G.PLAYER, "", m.position).position.distance_to(m.position)


func tick(_delta: float) -> void:
	n += 1
	if n == 1:
		hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
		way = (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - hq).normalized()
		for u in G.units_of(G.PLAYER) + G.units_of(G.ENEMY):
			if u.weapon != "":
				u.alive = false
		G.squads[G.PLAYER] = []
		for i in 6:
			main.spawn_unit("trooper", G.PLAYER, _at(10.0) + Vector3(i * 1.2, 0.0, 0.0))
		sq = G.squads_for(G.PLAYER)[0]
		sq.set_role("none")
		sq._go_hold(_at(10.0))
		sq.auto_job = "free"
		for i in 5:
			trap.append(main.spawn_unit("tank", G.ENEMY, _at(66.0) + Vector3(i * 2.0, 0.0, i * 1.0)))
	for t in trap:
		if is_instance_valid(t) and t.alive and t.position.distance_to(_at(66.0)) > 9.0 and n % 20 == 0:
			G.issue(G.ENEMY, {"type": "move", "units": [t], "pos": _at(66.0)})   # an ambush waits where it is
	var lead = G.staff[G.PLAYER].lead
	if n >= 60 and n < 60 * 25:   # raiders keep the alarm going
		lead._calm = 0.0
		if n % 60 == 0:
			lead._call_out(_at(60.0))
	far_men = maxi(far_men, sq.living().filter(func(m): return _out(m) > 28.0).size())
	if sq.leader != null and is_instance_valid(sq.leader):
		far_lead = maxf(far_lead, _out(sq.leader))
	if why == "" and sq.last_decision.begins_with("point man"):
		why = sq.last_decision
		print("pointman: at %d s: %s" % [n / 60, why])
	if sq.look.has("man"):
		looked = true
		man_was_lead = man_was_lead or sq.look["man"] == sq.leader
	if n < 60 * 45:
		return
	var saw: bool = why == "point man hit: pulled back" or why.contains("enemies: pulled back")
	# the first hit on anybody of a squad that is looking ends the look
	var one = sq.living()[-1] if not sq.living().is_empty() else null
	sq.look = {"man": one, "edge": _at(20.0), "spot": _at(60.0), "t": G.time, "hit": false}
	if one != null:
		G.PointMan.on_hit(one)
	G.PointMan.think(G.PLAYER)
	hit = not sq.look.has("man") and sq.holding and sq.last_decision == "point man hit: pulled back"
	var left: int = sq.living().size()
	var home: bool = left > 0 and sq.living().all(func(m): return _out(m) < 28.0)
	sq.attack(_at(60.0))   # an attack the player orders goes all the way
	var obeys: bool = not G.PointMan.on(sq)
	print("pointman: looked %s, pulled back in time %s, a hit ends it %s, officer went %s, most men out %d, officer at most %d m, %d of 6 left, home %s, an ordered attack goes on %s" % [looked, saw, hit, man_was_lead, far_men, roundi(far_lead), left, home, obeys])
	print("pointman: PASS" if looked and saw and hit and not man_was_lead and far_men <= 1 and far_lead < 28.0 and left >= 4 and home and obeys else "pointman: FAIL")
	main.end_test()
