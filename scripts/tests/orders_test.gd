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
	main.end_test()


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
			step = 9
		9:   # high ground: the post resolves to a cell at least as high as the clicked point, near it
			var best := Vector3.ZERO
			var best_lv := 0
			for cx in range(G.N):
				for cy in range(G.N):
					var c := Vector2i(cx, cy)
					if G.is_open(c) and G.level_at(G.cell_center(c)) > best_lv:
						best_lv = G.level_at(G.cell_center(c))
						best = G.cell_center(c)
			if best_lv == 0:
				results["high"] = true   # this map has no plateau: nothing to prove here
			else:
				var near := G.cell_center(G.nearest_open(G.cell_of(best + Vector3(-4.0, 0.0, 0.0))))
				var d: Vector3 = G.OrdersList.dest(u, _ent("high", near))
				results["high"] = G.level_at(d) >= G.level_at(near) and d.distance_to(near) <= G.OrdersList.HIGH_SEARCH * 1.5
			step = 10
		10:   # guard: the unit follows a friendly harvester, then the post is dropped when the harvester dies
			var hv = main.spawn_unit("harvester", G.PLAYER, Vector3(20.0, 0.0, 150.0))
			u.global_position = Vector3(24.0, 0.0, 150.0)
			G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "set", "entries": [_ent("guard", hv.position, {"t": hv}), _ent("move", A)]})
			t0 = now
			step = 11
			foe = hv
		11:
			if now - t0 > 2.0:
				results["guard"] = u.plan_i == 0 and u.guard_of == foe
				foe.die()
				t0 = now
				step = 12
		12:
			if u.plan_i >= 1 or now - t0 > 4.0:
				results["guard_ends"] = u.plan_i >= 1 and u.guard_of == null
				G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "set",
					"entries": [_ent("patrol", A, {"p2": B}), _ent("move", C)]})
				t0 = now
				step = 13
		13:   # patrol: it walks between A and B and stays on post A (never advances without an end)
			if now - t0 > 12.0:
				results["patrol"] = u.plan_i == 0 and u.patrol.size() == 2
				step = 14
		14:   # reorder / remove through the command path (what the ORDERS card calls)
			G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "set",
				"entries": [_ent("move", A), _ent("hold", B), _ent("move", C)]})
			G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "reorder", "i": 2, "to": 0})
			var r1: bool = u.plan[0]["k"] == "move" and u.plan[0]["p"].distance_to(C) < 0.01 and u.plan[2]["p"].distance_to(B) < 0.01
			G.issue(G.PLAYER, {"type": "orders", "units": [u], "mode": "remove", "i": 1})
			results["reorder_remove"] = r1 and u.plan.size() == 2 and u.plan[1]["k"] == "hold"
			# the card shows them and a drop on another row reorders
			var panel = main.hud.orders_panel
			main.selected = [u]
			panel.refresh()
			results["card"] = panel.shown and panel._rows.get_child_count() == 2
			panel.reorder(1, 0)
			results["card_drag"] = u.plan[0]["k"] == "hold"
			panel.remove_post(0)
			results["card_delete"] = u.plan.size() == 1
			# armed kinds from the keys: guard needs a friendly target, patrol needs two clicks
			main.orders_arm = "patrol"
			main._orders_click([u], A, Vector2.ZERO)
			var first_ok: bool = main.orders_first != null and u.plan.size() == 1
			main._orders_click([u], B, Vector2.ZERO)
			results["patrol_two_clicks"] = first_ok and u.plan.size() == 2 and u.plan[1]["k"] == "patrol" and u.plan[1]["p2"].distance_to(B) < 0.01
			main.orders_arm = "retreat"
			main._orders_click([u], A, Vector2.ZERO)
			results["retreat_entry"] = u.plan.size() == 3 and u.plan[2]["k"] == "retreat"
			main.orders_arm = ""
			main.orders_first = null
			var ok := true
			for k in results:
				ok = ok and results[k]
			print("ORDERS %s %s" % ["PASS" if ok else "FAIL", str(results)])
			main.end_test()
