# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=stuckwp (job #166): groups of troopers, tanks and harvesters follow a 3-leg waypoint route.
# FAIL if a unit stops short of a waypoint while its order is still active and no enemy is near,
# if a unit ends far from the last waypoint, or if any unit position is ever non-finite (NaN/inf).
extends RefCounted

const LIMIT := 150.0       # game seconds for the whole route
const STALL_SECS := 8.0    # no progress for this long with an active order = stuck
const NEAR := 3.0         # metres from the unit's own slot (the game accepts 3 + 4 x radius in a crowd)

var main
var units: Array = []      # {u, kind, pos, still, stuck}
var pts: Array = []
var t0 := -1.0
var next_check := 0.0
var bad_pos := ""
var stuck_log: Array = []


func tick(m) -> void:
	main = m
	if t0 < 0.0:
		_start()
		return
	_check_finite()
	for e in units:   # the moment a unit's route order ends: how far from its own slot?
		var w = e["u"]
		if is_instance_valid(w) and w.alive and w.hp < w.max_hp:
			e["hurt"] = true   # a shot-at unit may legitimately fall back: not a movement bug
		if not e.has("done") and is_instance_valid(w) and w.alive and not (w.order in ["move", "amove", "react"]):
			e["done"] = w.position.distance_to(e["slot"])
			e["done_order"] = w.order
			e["done_t"] = G.time - t0
	if OS.get_environment("STUCKWP_TRACE") != "":
		for e in units:
			var u = e["u"]
			if is_instance_valid(u) and u.alive:
				var key := "%s|%d|%s" % [u.order, u.waypoints.size(), str(u.retreating)]
				if e.get("key", "") != key:
					e["key"] = key
					print("  trace %s#%d t=%.1f %s at (%.0f,%.0f) goal (%.0f,%.0f) hp=%d/%d" % [e["kind"], u.get_instance_id() % 1000, G.time - t0, key, u.position.x, u.position.z, u.goal.x, u.goal.z, u.hp, u.max_hp])
	if OS.get_environment("STUCKWP_TRACE") == "2" and int((G.time - t0) * 10) % 20 == 0:
		for e in units:
			if e["kind"] == "harvester" and is_instance_valid(e["u"]):
				var h = e["u"]
				print("  hv#%d t=%.1f (%.1f,%.1f) rot=%.2f goal (%.0f,%.0f) path_i=%d/%d blocked=%.2f back=%.2f side=%.2f wait=%.2f stuck_n=%d near=%d" % [h.get_instance_id() % 1000, G.time - t0, h.position.x, h.position.z, h.rotation.y, h.goal.x, h.goal.z, h.path_i, h.path.size(), h.blocked_t, h.back_t, h.side_t, h.wait_t, h.stuck_n, G.units_near(h.position, 6.0).size()])
	if G.time >= next_check:
		next_check = G.time + 1.0
		if OS.get_environment("STUCKWP_FIGHT") == "":
			for u in G.units.duplicate():   # only movement is tested: the other side has no field army
				if u.team != G.PLAYER and u.alive:
					u.die()
		_check_stuck()
	var active := 0
	for e in units:
		if is_instance_valid(e["u"]) and e["u"].alive and e["u"].order in ["move", "amove", "react"]:
			active += 1
	if active == 0 or G.time - t0 > LIMIT:
		_finish()


func _free(c: Vector2i) -> Vector2i:
	return main._free_cell_near(c)


func _start() -> void:
	t0 = G.time
	var pb: Vector2i = _free(G.cell_of(Vector3(main.PLAYER_BASE.x, 0, main.PLAYER_BASE.y)))
	var eb: Vector2i = _free(G.cell_of(Vector3(main.ENEMY_BASE.x, 0, main.ENEMY_BASE.y)))
	var ids = G.astar.get_id_path(pb, eb, true)
	if ids.size() < 20:
		print("STUCKWP FAIL no route between bases (%d cells)" % ids.size())
		main.get_tree().quit(1)
		return
	for f in [0.25, 0.45, 0.6]:
		pts.append(G.cell_center(ids[int(ids.size() * f)]))
	var kinds := {"trooper": 8, "tank": 4, "harvester": 2}
	var n := 0
	var all: Array = []
	for kind in kinds:
		var grp: Array = []
		for i in kinds[kind]:
			var c: Vector2i = _free(pb + Vector2i(2 + (n % 6) * 2, 4 + (n / 6) * 2))
			n += 1
			var u = main.spawn_unit(kind, G.PLAYER, G.cell_center(c))
			grp.append(u)
			all.append(u)
			units.append({"u": u, "kind": kind, "pos": u.position, "spawn": u.position, "still": 0.0, "stuck": false})
	G.rebuild_hash()
	# Like a box selection: every unit in ONE order, so each gets its own slot at every waypoint.
	G.issue(G.PLAYER, {"type": "move", "units": all, "pos": pts[0]})
	G.issue(G.PLAYER, {"type": "move", "units": all, "pos": pts[1], "append": true})
	G.issue(G.PLAYER, {"type": "move", "units": all, "pos": pts[2], "append": true})
	for e in units:   # each unit's own slot at the last waypoint
		var q: Array = e["u"].waypoints
		e["slot"] = q[q.size() - 1]["p"] if not q.is_empty() else pts[2]


func _check_finite() -> void:
	for u in G.units:
		var p: Vector3 = u.position
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)) and bad_pos == "":
			bad_pos = "%s team %d at t=%.1f order=%s" % [u.kind, u.team, G.time - t0, u.order]


func _enemy_near(p: Vector3) -> bool:
	for o in G.units_near(p, 30.0):
		if o.team != G.PLAYER:
			return true
	return false


func _check_stuck() -> void:
	for e in units:
		var u = e["u"]
		if not is_instance_valid(u) or not u.alive or not (u.order in ["move", "amove"]):
			e["still"] = 0.0
			continue
		if u.position.distance_to(e["pos"]) > 0.5 or _enemy_near(u.position):
			e["pos"] = u.position
			e["still"] = 0.0
			continue
		e["still"] += 1.0
		if e["still"] >= STALL_SECS and not e["stuck"]:
			e["stuck"] = true
			var d: float = u.position.distance_to(u.goal)
			stuck_log.append("%s at (%.0f,%.0f) goal (%.0f,%.0f) dist %.1f t=%.0f" % [e["kind"], u.position.x, u.position.z, u.goal.x, u.goal.z, d, G.time - t0])


func _finish() -> void:
	var short := 0
	var lines: Array = []
	for e in units:
		var u = e["u"]
		if not is_instance_valid(u) or not u.alive:
			continue
		var d: float = e.get("done", u.position.distance_to(e["slot"])) - (u.radius * 4.0)   # crowd allowance as in unit.gd
		if e.get("hurt", false) or e.get("done_order", "") == "harvest":
			continue   # an idle harvester goes back to work by itself: it did arrive
		if d > NEAR and not _enemy_near(u.position):
			short += 1
			lines.append("%s order ended %.1f m short at t=%.0f (now %s) at (%.0f,%.0f) route_to_last=%s legs_left=%d spawn=(%.0f,%.0f) route_from_spawn=%sslot_open=%s slot_route=%s near_slot=%d" % [e["kind"], d, e.get("done_t", -1.0), u.order, u.position.x, u.position.z, G.has_route(u.position, pts[2]), u.waypoints.size(), e["spawn"].x, e["spawn"].z, G.has_route(e["spawn"], pts[0]), G.is_open(G.cell_of(e["slot"])), G.has_route(u.position, e["slot"]), G.units_near(e["slot"], 3.0).size()])
	var ok: bool = short == 0 and stuck_log.is_empty() and bad_pos == ""
	print("STUCKWP %s units=%d short=%d stuck=%d nonfinite=%s t=%.0f" % ["PASS" if ok else "FAIL", units.size(), short, stuck_log.size(), bad_pos if bad_pos != "" else "none", G.time - t0])
	for s in lines + stuck_log:
		print("  " + s)
	main.get_tree().quit(0 if ok else 1)
