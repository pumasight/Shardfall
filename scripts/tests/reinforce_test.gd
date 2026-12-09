# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=reinforce (job #188 part B): forward squads are filled first, the base last. No trickle (needs a group
# of 3), staging point behind the squad, base minimum kept, base-attack flip with a 30 s hold, exclusions, safe route,
# a squad losing badly pulls back and merges.
extends "res://scripts/tests/test_base.gd"

var step := 0
var t0 := 0.0
var home := Vector3.ZERO
var fpos := Vector3.ZERO
var fsq
var base_men: Array = []
var r := {}
var was_states := {}
var foe
var watcher
var t1 := 0.0


func _fail(msg: String) -> void:
	print("REINFORCE FAIL %s" % msg)
	main.end_test()


func _snap(p: Vector3) -> Vector3:
	return G.cell_center(G.nearest_open(G.cell_of(p)))


func _base_alive() -> int:
	var n := 0
	for u in base_men:
		if is_instance_valid(u) and u.alive and (u.squad == null or u.squad != fsq):
			n += 1
	return n


func tick(_delta: float) -> void:
	var now: float = main.test_t
	match step:
		0:
			for x in G.units.duplicate():
				if x.team == G.PLAYER and x.weapon != "":
					if x.squad != null:
						x.squad.remove(x)
					x.alive = false
					G.units.erase(x)
			G.squads[G.PLAYER] = []
			G.Reinforce.reset()
			G.Company.reset()
			G.HarvGuard.reset()
			G.Truce.active = false
			was_states = G.Features._snap.get("states", {}).duplicate()
			for f in ["hill_garrison", "protect_harvesters", "squad_reinforce", "idle_assign"]:
				G.Features._snap["states"][f] = "off"
			var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
			home = hq.position
			var eh = G.nearest_building(G.ENEMY, "hq", home)
			var away: Vector3 = (home - eh.position).normalized() if eh != null else Vector3(-1.0, 0.0, 0.0)
			fpos = home
			for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 3.14]:
				var d: Vector3 = away.rotated(Vector3.UP, a)
				var p: Vector3 = _snap(home + d * 62.0)
				if p.distance_to(home) >= 50.0:
					fpos = p
					break
			if fpos == home:
				_fail("no open forward spot")
				return
			var first = null
			var fwd: Array = []
			for i in 6:
				var fu = main.spawn_unit("trooper", G.PLAYER, home + Vector3(float(i % 3) * 2.0, 0.0, -10.0 + float(i / 3) * 2.0))
				fwd.append(fu)
				first = first if first != null else fu
			for i in 6:   # sent out earlier: now forward
				fwd[i].position = fpos + Vector3(float(i % 3) * 2.0, 0.0, float(i / 3) * 2.0)
				fwd[i].guard = fwd[i].position   # its post is where it stands now
			fsq = first.squad
			for i in 5:
				base_men.append(main.spawn_unit("trooper", G.PLAYER, _snap(home + Vector3(8.0 + float(i) * 2.0, 0.0, 10.0))))
			t0 = now
			step = 1
		1:   # let squads settle (peak recorded); then kill 3 of the forward six
			if now - t0 > 4.0:
				if fsq._peak < 6:
					_fail("peak %d" % fsq._peak)
					return
				var n := 0
				for m in fsq.living():
					if n < 3:
						m.alive = false
						fsq.remove(m)
						G.units.erase(m)
						n += 1
				t0 = now
				step = 2
		2:   # 5 base men, minimum 3 -> only 2 spare: no trickle
			if now - t0 > 7.0:
				r["no_trickle"] = G.Reinforce.mission[G.PLAYER].is_empty() and G.Reinforce.sent_groups == 0
				for i in 2:
					base_men.append(main.spawn_unit("trooper", G.PLAYER, _snap(home + Vector3(8.0 + float(i) * 2.0, 0.0, 14.0))))
				t0 = now
				step = 3
		3:   # 7 base men: 4 spare -> a group of 3 gathers behind the squad
			var m: Dictionary = G.Reinforce.mission[G.PLAYER]
			if not m.is_empty():
				var st: Vector3 = m["staging"]
				r["group3"] = m["group"].size() == 3
				r["staging_behind"] = st.distance_to(fsq._centre()) <= 20.0 and st.distance_to(home) < fpos.distance_to(home)
				step = 4
			elif now - t0 > 15.0:
				_fail("no gather mission started role=%s cd=%.0f locked=%s log=%s sent=%d on=%s fwd=%s peak=%d living=%d spares=%d base_first=%s score=%.0f" % [fsq.role, fsq._centre().distance_to(home), str(fsq.locked), str(G.Reinforce.log_lines), G.Reinforce.sent_groups, str(G.Features.on("reinforce")), str(G.Reinforce.is_forward(fsq, home)), fsq._peak, fsq.living().size(), G.Reinforce.spares(G.PLAYER, fpos).size(), str(G.Reinforce.base_first(G.PLAYER)), G.Reinforce.score(fsq)])
		4:   # they go in together; forward squad full, base keeps its minimum
			if G.Reinforce.sent_groups >= 1:
				r["forward_full"] = fsq.living().size() >= 6
				var left := 0
				for u in G.units:
					if u.team == G.PLAYER and u.alive and u.weapon != "" and (u.squad == null or u.squad != fsq) \
							and u.position.distance_to(home) < 40.0:
						left += 1
				r["base_min_kept"] = left >= G.Reinforce.base_min[G.PLAYER]
				step = 5
			elif now - t0 > 120.0:
				_fail("group never went in")
		5:   # flip: base attacked -> base first for 30 s after the last hit, then forward-first again (no flap)
			G.Company.attacked_t[G.PLAYER] = G.time
			var a: bool = G.Reinforce.base_first(G.PLAYER) and G.Reinforce.min_now(G.PLAYER) == G.Reinforce.base_min[G.PLAYER] * 2
			G.Company.attacked_t[G.PLAYER] = G.time - 20.0
			var b: bool = G.Reinforce.base_first(G.PLAYER)
			G.Company.attacked_t[G.PLAYER] = G.time - 31.0
			var c: bool = not G.Reinforce.base_first(G.PLAYER) and G.Reinforce.min_now(G.PLAYER) == G.Reinforce.base_min[G.PLAYER]
			r["flip_hold"] = a and b and c
			G.issue(G.PLAYER, {"type": "base_min", "delta": 2})
			r["base_min_cmd"] = G.Reinforce.base_min[G.PLAYER] == G.Reinforce.BASE_MIN_DEFAULT + 2
			G.issue(G.PLAYER, {"type": "base_min", "delta": -2})
			# #188b: a harvester hit starts the flip; alone via G.issue; panel keeps the shown numbers in step
			G.Company.attacked_t[G.PLAYER] = -INF
			var hv = null
			for u in G.units:
				if u.team == G.PLAYER and u.alive and u.kind == "harvester":
					hv = u
			if hv != null:
				G.notify_attacked(hv, null)
			r["harv_flip"] = hv == null or G.Reinforce.base_first(G.PLAYER)
			G.Company.attacked_t[G.PLAYER] = G.time - 31.0
			G.issue(G.PLAYER, {"type": "alone", "squad": fsq, "on": true})
			var al: bool = fsq.alone_on_purpose and not G.Reinforce.is_forward(fsq, home)
			G.issue(G.PLAYER, {"type": "alone", "squad": fsq, "on": false})
			r["alone_cmd"] = al and not fsq.alone_on_purpose
			# exclusions
			var sc = main.spawn_unit("scout", G.PLAYER, _snap(fpos + Vector3(10.0, 0.0, 10.0)))
			var ex: bool = sc.squad == null or not G.Reinforce.is_forward(sc.squad, home)
			fsq.alone_on_purpose = true
			ex = ex and not G.Reinforce.is_forward(fsq, home)
			fsq.alone_on_purpose = false
			r["exclusions"] = ex and G.Reinforce.is_forward(fsq, home)
			var a0 := _snap(fpos + Vector3(-30.0, 0.0, 0.0))
			var b0 := _snap(fpos + Vector3(30.0, 0.0, 0.0))
			r["route_direct"] = G.Reinforce.route(G.PLAYER, a0, b0).size() == 1
			foe = main.spawn_unit("tank", G.ENEMY, fpos + Vector3(0.0, 0.0, 3.0))
			watcher = main.spawn_unit("sensor", G.PLAYER, fpos + Vector3(2.0, 0.0, -2.0))   # gives vision of it
			t1 = now
			step = 8
		8:   # a moment later (vision updated): a known enemy beside the line makes a detour (2 points)
			if now - t1 < 2.0:
				return
			var a1 := _snap(fpos + Vector3(-30.0, 0.0, 0.0))
			var b1 := _snap(fpos + Vector3(30.0, 0.0, 0.0))
			r["route"] = G.Reinforce.route(G.PLAYER, a1, b1).size() == 2
			for z in [foe, watcher]:
				if is_instance_valid(z):
					z.alive = false
					G.units.erase(z)
			# merge: the forward squad is cut to 2 and base spares exist -> it pulls back to the staging point
			var k := 0
			var kill_n: int = fsq.living().size() - 2
			for m in fsq.living():
				if k < kill_n and m.squad == fsq:
					m.alive = false
					fsq.remove(m)
					G.units.erase(m)
					k += 1
			for i in 4:
				base_men.append(main.spawn_unit("trooper", G.PLAYER, _snap(home + Vector3(8.0 + float(i) * 2.0, 0.0, 18.0))))
			t0 = now
			step = 6
		6:
			if G.Reinforce.merges >= 1:
				r["merge"] = true
				step = 7
			elif now - t0 > 60.0:
				r["merge"] = false
				step = 7
		7:
			G.Features._snap["states"] = was_states
			var ok := true
			for k in r:
				ok = ok and r[k]
			print("REINFORCE %s %s" % ["PASS" if ok else "FAIL", JSON.stringify(r)])
			main.end_test()
