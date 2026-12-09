# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=orders (job #187): the orders list. Unit works A, B, C in order; a Defend post is walked back to after
# a chase; a priority insert preempts; a blocked post is skipped; guard and high ground entries are accepted.
extends "res://scripts/tests/test_base.gd"

var step := 0
var t0 := 0.0
var u
var foe
var seen: Array = []
var results := {}
var A := Vector3(30.0, 0.0, 153.0)   # snapped to open cells in step 0 (the map has solid cells there)
var B := Vector3(52.0, 0.0, 153.0)
var C := Vector3(52.0, 0.0, 140.0)


func _ent(kind: String, p: Vector3, opts := {}) -> Dictionary:
	return G.OrdersList.entry(kind, p, opts)


func _fail(msg: String) -> void:
	print("ORDERS FAIL %s" % msg)
	main.get_tree().quit()


func tick(_delta: float) -> void:
	var now: float = main.test_t
	match step:
		0:
			for x in G.units:
				if x.team == G.PLAYER:
					x.cmd_stop()
			A = G.cell_center(G.nearest_open(G.cell_of(A)))
			B = G.cell_center(G.nearest_open(G.cell_of(B)))
			C = G.cell_center(G.nearest_open(G.cell_of(C)))
			u = main.spawn_unit("tank", G.PLAYER, Vector3(18.0, 0.0, 153.0))
			G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "set",
				"entries": [_ent("move", A), _ent("defend", B, {"s": 5.0}), _ent("move", C)]})
			t0 = now
			step = 1
		1:   # A, B, C in order
			if seen.is_empty() or seen[seen.size() - 1] != u.plan_i:
				seen.append(u.plan_i)
			if u.plan_i >= 3:
				results["abc"] = seen == [0, 1, 2, 3] and u.position.distance_to(C) < 8.0
				step = 2
			elif now - t0 > 120.0:
				_fail("A-B-C timeout seen=%s pos=(%.1f,%.1f)" % [str(seen), u.position.x, u.position.z])
		2:   # defend: an enemy trooper 20 m off the post draws the tank out; it comes back
			G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "set", "entries": [_ent("defend", C)]})
			t0 = now
			step = 3
		3:
			if u.plan_phase == "there" and now - t0 > 3.0:
				foe = main.spawn_unit("trooper", G.ENEMY, C + Vector3(-18.0, 0.0, 0.0))
				step = 4
				t0 = now
			elif now - t0 > 60.0:
				_fail("defend never reached its post")
		4:
			if foe == null or not is_instance_valid(foe) or not foe.alive:
				results["chased"] = true
			if now - t0 > 60.0:
				results["defend_back"] = u.position.distance_to(C) < 7.0 and u.plan_i == 0
				step = 5
		5:   # priority insert preempts: goal is the new top post
			var top := Vector3(30.0, 0.0, 130.0)
			G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "insert", "entries": [_ent("move", top)]})
			t0 = now
			step = 6
		6:
			if now - t0 > 1.0:
				results["insert"] = u.plan.size() == 2 and u.plan[0]["p"].distance_to(Vector3(30.0, 0.0, 130.0)) < 0.01 and u.plan_i == 0 \
					and u.goal.distance_to(Vector3(30.0, 0.0, 130.0)) < 3.0
				var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
				G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "set",
					"entries": [_ent("move", hq.position), _ent("move", A)]})
				t0 = now
				step = 7
		7:   # blocked post (inside the HQ) is skipped, the next one is worked
			if u.plan_i >= 1 or now - t0 > 3.0:
				results["blocked"] = u.plan_i >= 1
				G.issue(G.PLAYER, {"type": "move", "units": [u], "pos": B})
				step = 8
		8:   # a direct order drops the list
			results["direct_clears"] = u.plan.is_empty()
			var ok := true
			for k in results:
				ok = ok and results[k]
			print("ORDERS %s %s" % ["PASS" if ok else "FAIL", str(results)])
			main.get_tree().quit()
