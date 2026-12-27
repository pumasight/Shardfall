# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #174: plateaus that overlook a team's base and crystal fields get a standing garrison of a few
## infantry (taken from free, un-ordered men, like #171), so an enemy cannot simply walk up and take them.
## Team-neutral (the enemy does the same on its own side). Rules: a hill needs MIN_ARMED fighters on the team
## (2nd hill: MIN_ARMED_2); the base keeps MIN_HOME men; a unit the player ordered is never taken and any player
## order clears the post (`hill_post` = -1). When foes come near a garrisoned hill the team says so and sends help;
## a hill that fell is retaken. Display: scripts/overlay.gd draws a steady ring (switch "hill_garrison", F4).

const EVERY := 3.0
const GARRISON := 3           # men per hill
const MAX_HILLS := 2
const MIN_ARMED := 6          # fighters the team needs before the first hill is manned
const MIN_ARMED_2 := 12       # ...and before the second
const COVER_RANGE := 70.0     # m: a hill covers a place this close (score falls off linearly)
const MIN_SCORE := 0.3
const THREAT_R := 14.0        # m around the hill centre: foes here mean "attacked / climbing"
const ALERT_GAP := 20.0       # s between two messages / reinforcements for one hill
const HELP_RANGE := 90.0
const KEEP_SQUAD := 3         # a squad is never stripped below this many men by the garrison
static var _t := [0.0, 0.0]
static var _held := [{}, {}]      # team -> hill index -> true once the garrison stood there
static var _alert := [{}, {}]     # team -> hill index -> game time of the last alert
static var _said := [{}, {}]
static var counts := [{}, {}]     # team -> hill index -> men on the hill (for the overlay)
static var posted_count := 0      # posts given (tests / debug)
static var helped_count := 0      # reinforcements sent
static var last_text := ""


static func reset() -> void:
	_t = [0.0, 0.0]
	_held = [{}, {}]
	_alert = [{}, {}]
	_said = [{}, {}]
	counts = [{}, {}]
	posted_count = 0
	helped_count = 0
	last_text = ""


static func hill_name(team: int, idx: int) -> String:
	var hq = G.nearest_building(team, "hq", Vector3.ZERO)
	var c: Vector3 = G.cell_center(G.hills[idx]["hill"])
	var from: Vector3 = hq.position if hq != null else Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)
	return "%s ridge" % G.Levelling.compass(c - from)


## Hills worth manning, best first: [[score, index], ...]. A hill scores by how close it is to the HQ, the
## refineries and the crystal fields next to them, and gets a bonus for its height. Hills nearer the foe's
## HQ than ours are left alone.
static func ranked(team: int) -> Array:
	var hq = G.nearest_building(team, "hq", Vector3.ZERO)
	if hq == null:
		return []
	var keys: Array = [hq.position]
	for b in G.buildings:
		if b.team == team and b.alive and b.kind == "refinery":
			keys.append(b.position)
	var foe_hq = G.nearest_building(1 - team, "hq", hq.position)
	var out: Array = []
	for i in G.hills.size():
		var p: Dictionary = G.hills[i]
		var c: Vector3 = G.cell_center(p["hill"])
		if foe_hq != null and c.distance_to(foe_hq.position) < c.distance_to(hq.position):
			continue
		var field: Vector3 = G.cell_center(p["field"])
		var pts: Array = keys.duplicate()
		if field.distance_to(hq.position) < 130.0:
			pts.append(field)   # a field our harvesters work
		var s := 0.0
		for k in pts:
			s += maxf(0.0, 1.0 - c.distance_to(k) / COVER_RANGE)
		s += 0.1   # height bonus (every plateau top is the same level today)
		if s >= MIN_SCORE:
			out.append([s, i])
	out.sort_custom(func(a, b): return a[0] > b[0])
	return out


static func post_pos(idx: int, n: int) -> Vector3:
	var c: Vector3 = G.cell_center(G.hills[idx]["hill"])
	var a := TAU * float(n) / float(GARRISON) + 0.6
	return c + Vector3(cos(a), 0.0, sin(a)) * 3.0


static func men_on(team: int, idx: int) -> Array:
	return G.units.filter(func(u): return u.team == team and u.alive and u.hill_post == idx)


static func tick(team: int, delta: float) -> void:
	_t[team] += delta
	if _t[team] < EVERY:
		return
	_t[team] = 0.0
	if G.hills.is_empty() or not G.Features.on("hill_garrison"):
		return
	var hq = G.nearest_building(team, "hq", Vector3.ZERO)
	if hq == null:
		return
	var armed := 0
	var home_n := 0
	for u in G.units:
		if u.team == team and u.alive and u.weapon != "" and u.kind != "harvester":
			armed += 1
			if u.guard_of == null and u.hill_post < 0 and u.position.distance_to(hq.position) <= G.HarvGuard.HOME_RADIUS:
				home_n += 1
	var rk := ranked(team)
	var wanted := 0
	if armed >= MIN_ARMED:
		wanted = 1
	if armed >= MIN_ARMED_2:
		wanted = MAX_HILLS
	counts[team] = {}
	for e in rk:
		counts[team][e[1]] = men_on(team, e[1]).size()
	for r in mini(wanted, rk.size()):
		var idx: int = rk[r][1]
		var have: Array = men_on(team, idx)
		if have.size() < GARRISON:
			home_n = _fill(team, idx, have.size(), hq, home_n)
	for e in rk:
		_watch(team, e[1], hq, home_n)


static func _free_men(team: int, near: Vector3) -> Array:
	var out: Array = []
	for u in G.units:
		if u.team == team and G.HarvGuard.free_unit(u, team) and not (u.squad != null and u.squad.stays_whole()) and G.squad_class(u) == "infantry" and u.hill_post < 0 \
				and u.position.distance_to(near) <= HELP_RANGE:
			out.append(u)
	out.sort_custom(func(a, b): return a.position.distance_squared_to(near) < b.position.distance_squared_to(near))
	return out


static func _fill(team: int, idx: int, have: int, hq, home_n: int) -> int:
	var c: Vector3 = G.cell_center(G.hills[idx]["hill"])
	var squad = null
	var taken := {}
	for u in _free_men(team, c):
		if have >= GARRISON:
			break
		if u.squad != null and u.squad.living().size() - int(taken.get(u.squad, 0)) <= KEEP_SQUAD:
			continue   # leave idle squads whole
		if u.position.distance_to(hq.position) <= G.HarvGuard.HOME_RADIUS:
			if home_n - 1 < G.HarvGuard.MIN_HOME:
				continue
			home_n -= 1
		var sq = u.squad
		if sq != null:
			taken[sq] = int(taken.get(sq, 0)) + 1
		G.issue(team, {"type": "move", "units": [u], "pos": post_pos(idx, have), "auto": true, "from_squad": true})
		u.hill_post = idx
		if sq != null and not sq.locked and sq.leader != u:
			sq.remove(u)   # the man now belongs to the hill, not to an idle squad that may be re-tasked
		if squad == null and sq != null:
			squad = sq
		have += 1
		posted_count += 1
	if squad != null:
		_say(team, idx, "%s squad holds the %s." % [squad.name, hill_name(team, idx)], Color(0.75, 0.9, 1.0))
	if have > 0:
		_held[team][idx] = true
	return home_n


static func _say(team: int, idx: int, text: String, col: Color, kind := "report") -> void:
	last_text = text
	if team != G.PLAYER or G.hud == null:
		return
	if G.time - float(_said[team].get(idx, -INF)) < ALERT_GAP and kind == "report":
		return
	_said[team][idx] = G.time
	G.hud.alert(text, col, G.cell_center(G.hills[idx]["hill"]), kind)


## Foes at the hill: say so once per ALERT_GAP and send nearby free men; if the garrison is gone, retake it.
static func _watch(team: int, idx: int, hq, home_n: int) -> void:
	if not _held[team].get(idx, false):
		return
	var c: Vector3 = G.cell_center(G.hills[idx]["hill"])
	var foes := 0
	for u in G.units_near(c, THREAT_R):
		if u.team != team and u.alive:
			foes += 1
	if foes == 0:
		return
	if G.time - float(_alert[team].get(idx, -INF)) < ALERT_GAP:
		return
	_alert[team][idx] = G.time
	var mine: int = men_on(team, idx).filter(func(u): return u.position.distance_to(c) <= THREAT_R + 6.0).size()   # men really there
	var nm := hill_name(team, idx)
	var helpers: Array = _free_men(team, c)
	var send: Array = []
	for u in helpers:
		if send.size() >= maxi(foes, 2) + (3 if mine == 0 else 0):
			break
		if u.position.distance_to(hq.position) <= G.HarvGuard.HOME_RADIUS:
			if home_n - 1 < G.HarvGuard.MIN_HOME:
				continue
			home_n -= 1
		send.append(u)
	if not send.is_empty():
		G.issue(team, {"type": "amove", "units": send, "pos": c, "auto": true, "from_squad": true})
		helped_count += send.size()
	var who: String = "%s" % send[0].squad.name if (not send.is_empty() and send[0].squad != null) else "The reserve"
	if mine == 0:
		_say(team, idx, "Enemy took the %s, %s counter-attacks." % [nm, who], Color(1.0, 0.55, 0.3), "support_request")
	else:
		_say(team, idx, "The %s garrison is under attack (%d foes). %s." % [nm, foes, ("%s is reinforcing" % who) if not send.is_empty() else "No help free"], Color(1.0, 0.7, 0.3), "support_request")
