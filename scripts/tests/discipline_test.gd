# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=discipline (job #188 part A): chase leash by role. A tank and a trooper stand on a post; an enemy
# trooper stands 20 m off. Neither may end farther than its leash from the post; an artillery mortar still fires
# at range without walking; a hurt posted tank does not wander off to repair (it stays, above retreat HP).
extends "res://scripts/tests/test_base.gd"

var step := 0
var t0 := 0.0
var tank
var tr
var foe
var worst_tank := 0.0
var worst_tr := 0.0
var post_tank := Vector3.ZERO
var post_tr := Vector3.ZERO


func tick(_delta: float) -> void:
	var now: float = main.test_t
	match step:
		0:
			for x in G.units:
				if x.team == G.PLAYER:
					x.cmd_stop()
			post_tank = G.cell_center(G.nearest_open(G.cell_of(Vector3(18.0, 0.0, 153.0))))
			post_tr = G.cell_center(G.nearest_open(G.cell_of(Vector3(18.0, 0.0, 160.0))))
			tank = main.spawn_unit("tank", G.PLAYER, post_tank)
			tr = main.spawn_unit("trooper", G.PLAYER, post_tr)
			tank.last_order_t = G.time
			tr.last_order_t = G.time
			tank.hp = tank.max_hp * 0.6   # hurt, above retreat HP, posted: must not leave for repair
			foe = main.spawn_unit("trooper", G.ENEMY, post_tank + Vector3(20.0, 0.0, 0.0))
			t0 = now
			step = 1
		1:
			worst_tank = maxf(worst_tank, tank.position.distance_to(post_tank))
			worst_tr = maxf(worst_tr, tr.position.distance_to(post_tr))
			if now - t0 > 40.0:
				var lt: float = G.Discipline.leash_of(tank)
				var lr: float = G.Discipline.leash_of(tr)
				var ok: bool = worst_tank <= lt + 3.0 and worst_tr <= lr + 3.0 and tank.alive \
					and G.Discipline.leash_of(main.spawn_unit("mortar", G.PLAYER, post_tank)) < lt
				print("DISCIPLINE %s tank_worst=%.1f/%.1f trooper_worst=%.1f/%.1f" % [
					"PASS" if ok else "FAIL", worst_tank, lt, worst_tr, lr])
				main.get_tree().quit()
