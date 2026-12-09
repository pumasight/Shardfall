# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=post | postmixed | postpass (job #185): units sent to a spot must still be there a minute after they arrive.
# Modes: post = tanks (4 tanks) | mixed (3 tanks + 4 troopers, one company) | passer (tanks, an enemy walks past at long range).
extends RefCounted

const WAIT := 60.0        # game seconds to watch after arrival
const LIMIT := 60.0       # game seconds allowed to arrive
const LEASH_MAX := 18.0   # metres: never farther than the chase leash (+ slack) from the post, ever
const DRIFT := 4.0        # metres (2 cells) a unit may move from where it stopped

var t0 := -1.0
var t_arrive := -1.0
var units: Array = []     # {u, kind, anchor, worst}
var mode := "tanks"
var foe = null


func tick(m) -> void:
	if t0 < 0.0:
		_start(m)
		return
	if G.time >= int(G.time) and fposmod(G.time, 1.0) < 0.05:
		for u in G.units.duplicate():
			if u.team != G.PLAYER and u.alive and u != foe:
				u.die()   # only the passer may be an enemy
	if t_arrive < 0.0:
		var moving := units.any(func(e): return is_instance_valid(e["u"]) and e["u"].alive and e["u"].order in ["move", "amove"])
		if not moving or G.time - t0 > LIMIT:
			t_arrive = G.time
			for e in units:
				e["anchor"] = e["u"].guard   # the spot the order ended on (the unit may have stepped aside since)
			if mode == "passer":
				_spawn_passer(m)
		return
	if OS.get_environment("POST_TRACE") != "" and fposmod(G.time - t_arrive, 3.0) < 0.017:
		for e in units:
			var w = e["u"]
			if is_instance_valid(w) and w.alive and e["kind"] == OS.get_environment("POST_TRACE"):
				print("  t=%.0f %s#%d order=%s pos=(%.0f,%.0f) anchor=(%.0f,%.0f) guard=(%.0f,%.0f) target=%s sq=%s" % [G.time - t_arrive, e["kind"], w.get_instance_id() % 1000, w.order, w.position.x, w.position.z, e["anchor"].x, e["anchor"].z, w.guard.x, w.guard.z, str(w.target != null), str(w.squad.name if w.squad else "-")])
	for e in units:
		var u = e["u"]
		if is_instance_valid(u) and u.alive:
			e["worst"] = maxf(e["worst"], u.position.distance_to(e["anchor"]))
	if foe != null and is_instance_valid(foe) and foe.alive and G.time - t_arrive >= WAIT * 0.5:
		foe.die()   # the passer is gone; whoever chased it must walk back
	if G.time - t_arrive >= WAIT:
		_finish(m)


func _start(m) -> void:
	t0 = G.time
	var tm: String = OS.get_environment("SHARDFALL_TEST")   # post | postmixed | postpass
	mode = {"postmixed": "mixed", "postpass": "passer"}.get(tm, "tanks")
	for u in G.units.duplicate():
		if u.squad != null:
			u.squad.remove(u)
		if u.team == G.PLAYER and (u.kind == "harvester" or u.weapon != ""):
			u.alive = false
			G.units.erase(u)
		elif u.team != G.PLAYER:
			u.die()
	G.squads[G.PLAYER] = []
	G.Company.reset()
	var base: Vector3 = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
	var toward := (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - base).normalized()
	var side := Vector3(-toward.z, 0.0, toward.x)
	var kinds: Array = ["tank", "tank", "tank", "tank"]
	if mode == "mixed":
		kinds = ["tank", "tank", "tank", "trooper", "trooper", "trooper", "trooper"]
	var all: Array = []
	for i in kinds.size():
		var p: Vector3 = base + toward * 12.0 + side * ((i - 2) * 3.0)
		var u = m.spawn_unit(kinds[i], G.PLAYER, G.cell_center(G.nearest_open(G.cell_of(p))))
		all.append(u)
		units.append({"u": u, "kind": kinds[i], "anchor": u.position, "worst": 0.0})
	G.rebuild_hash()
	var dest: Vector3 = G.cell_center(G.nearest_open(G.cell_of(base + toward * 45.0)))
	G.issue(G.PLAYER, {"type": "move", "units": all, "pos": dest})


func _spawn_passer(m) -> void:
	var c := Vector3.ZERO
	for e in units:
		c += e["u"].position / units.size()
	var toward := (Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - c).normalized()
	var side := Vector3(-toward.z, 0.0, toward.x)
	var a: Vector3 = c + toward * 8.0 + side * 34.0   # about 34 m away: beyond sight, inside shared reach
	var b: Vector3 = c + toward * 8.0 - side * 34.0
	foe = m.spawn_unit("tank", G.ENEMY, G.cell_center(G.nearest_open(G.cell_of(a))))
	foe.hp = 100000.0
	foe.max_hp = 100000.0
	foe.dmg = 0.0   # harmless: the test is about leashes, not about wounded units retreating
	foe.cmd_move(G.cell_center(G.nearest_open(G.cell_of(b))))


func _finish(m) -> void:
	var bad: Array = []
	var line := ""
	for e in units:
		var u = e["u"]
		if not is_instance_valid(u) or not u.alive:
			bad.append("%s died" % e["kind"])
			continue
		var end: float = u.position.distance_to(e["anchor"])
		line += " %s:%.1f(end %.1f)" % [e["kind"], e["worst"], end]
		if end > DRIFT or e["worst"] > LEASH_MAX:
			bad.append("%s ended %.1f m from its post, worst %.1f (order=%s)" % [e["kind"], end, e["worst"], u.order])
	print("POST %s mode=%s arrived_at=%.0fs worst_drift:%s %s" % ["PASS" if bad.is_empty() else "FAIL", mode, t_arrive - t0, line, str(bad)])
	m.get_tree().quit(0 if bad.is_empty() else 1)
