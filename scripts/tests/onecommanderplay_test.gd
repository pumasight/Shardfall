# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=onecommanderplay: a real running game on level 7 with one commander and the supply bar. He is ordered at
# the enemy base at 1:30, others must join him on their own feet, and a squad low on supply must walk home and refill.
extends "res://scripts/tests/test_base.gd"

const END := 240.0
var n := 0
var most := 0
var closest := INF
var hungry = null
var refills := 0
var refilled := false
var ordered := false


func tick(_d: float) -> void:
	n += 1
	var crew = G.staff[G.PLAYER].lead.crew
	if n == 1:   # enough men for five squads, so the test does not wait for the barracks
		var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
		for i in 20:
			main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(8.0 + (i % 5) * 2.0, 0.0, 8.0 + (i / 5) * 2.0))
	if n % 60 != 0:
		return
	var boss = crew.commander()
	if boss != null and not ordered and G.time >= 90.0:
		ordered = true
		G.issue(G.PLAYER, {"type": "amove", "units": [boss.leader], "pos": G.nearest_building(G.ENEMY, "hq", Vector3.ZERO).position})
	most = maxi(most, crew.joined.size())
	for sq in crew.joined:
		if not sq.living().is_empty() and boss != null:
			closest = minf(closest, sq._centre().distance_to(boss._centre()))
	if hungry == null and G.time >= 60.0 and not ordered:
		for sq in G.squads_for(G.PLAYER):
			if sq.auto_job == "forward" and sq._centre().distance_to(sq._home()) > 50.0:
				hungry = sq
				for m in sq.living():
					m.supply = 20.0
				break
	if hungry != null:
		if crew.refill.has(hungry):
			refills = 1
		elif refills == 1 and G.Supply.of_squad(hungry) >= 80.0:
			refilled = true
	if n % 1200 == 0:
		print("  %d s: turrets %d %s" % [int(G.time), G.staff[0].turrets.guns().size(), G.squads_for(G.PLAYER).map(func(q): return "%s %s %d men %d%% %d m" % [q.name, q.auto_job, q.living().size(), int(G.Supply.of_squad(q)), int(q._centre().distance_to(q._home()))])])
	var ok: bool = ordered and most > 0 and closest < 20.0 and refilled
	if (ok and G.time >= 150.0) or G.time >= END or G.game_over:
		print("onecommanderplay: %s most joined %d, nearest to him %.0f m, went home %s, refilled %s" % ["PASS" if ok else "FAIL", most, closest, refills == 1, refilled])
		main.end_test()
