# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #171: idle fighting units protect the economy first. Every few seconds each team looks for
## harvesters with fewer than PER_HARVESTER guards and sends idle, rested, un-ordered fighters to guard them
## (the ordinary guard order of #83, flagged `auto_guard` so squads and leaders may still re-task them at once).
## Team-neutral: the player's and the enemy's units follow the same rule. It keeps MIN_HOME armed units at the
## base (a squad's own home-guard post does not count as an order, #205), never touches a unit the player ordered in the last PLAYER_ORDER_QUIET seconds, a squad that holds, is
## locked, has a role or an objective, or a unit with a guard order of its own (#160: those never lapse).
## Also warns the player once when a harvester is lost.

const EVERY := 3.0               # game seconds between looks
const PER_HARVESTER := 3         # guards wanted on each harvester
const MIN_HOME := 3              # armed units kept near the Command Center (when the team has that many)
const HOME_RADIUS := 45.0        # m around the Command Center that count as "at home"
const PLAYER_ORDER_QUIET := G.POSTED_SECS # s after the player's own order during which a unit is left alone
const FIT_HP := 0.9
const MSG_GAP := 20.0            # s between two log lines about the same harvester
static var _t := [0.0, 0.0]
static var _last_harv := [-1, -1]
static var _said := {}           # harvester -> game time of its last log line
static var assigned_count := 0   # guard orders given (tests / debug)


static func reset() -> void:
	_t = [0.0, 0.0]
	_last_harv = [-1, -1]
	_said = {}
	assigned_count = 0


static func guards_of(h) -> int:
	var n := 0
	for u in G.units:
		if u.alive and u.guard_of == h:
			n += 1
	return n


## True when the unit may be sent: idle, fit, not under the player's or a squad's own orders.
static func free_unit(u, team: int) -> bool:
	if not u.alive or u.team != team or u.weapon == "" or u.kind == "harvester" or not u.can_guard():
		return false
	if u.hill_post >= 0 or u.order != "idle" or u.guard_of != null or not u.waypoints.is_empty() or u.hold_ground or u.garrison:
		return false
	if u.riding != null or u.ferry_goal != null or u.auto_fixing or u.retreating or u.hp < u.max_hp * FIT_HP:
		return false
	var sq = u.squad
	# #205: a squad's own "standing guard" order stamps last_order_t too (G.issue cannot tell it from the player's),
	# so a home-guard squad's men are not "recently ordered by the player".
	var home_only: bool = sq != null and _only_home_guard(sq)
	if (G.time - u.last_order_t < PLAYER_ORDER_QUIET and not home_only) or G.squad_class(u) == "support":
		return false
	if sq != null and G.Company.on():
		var al: Array = sq.living()   # #181: a company stays together; its officer sends it as a whole (leader_goals)
		var c: Dictionary = G.Company.counts(al)
		if c["veh"] > 0 and (G.squad_class(u) == "vehicle" or c["inf"] - 1 < G.Company.want_infantry(c["veh"])) and c["inf"] > 0:
			return false
	if sq != null and (sq.patrolling or sq.locked or sq.defend_b != null or (sq.holding and not _only_home_guard(sq))):
		return false
	if sq != null and (sq.role != "none" or not sq.objective.is_empty()) and not _only_home_guard(sq):
		return false
	return true


## #205: a squad whose only job is the leader's own "standing guard at the base" is not on a real order: its men
## may go and guard harvesters (the base still keeps MIN_HOME in tick()). Any other role or objective is real.
static func _only_home_guard(sq) -> bool:
	if sq.role == "defense" and sq.auto_job == ("base" if G.Features.on("one_commander") and sq.team == G.PLAYER else "free") and sq.led() and not sq.gathering and not sq.locked:
		return true   # an officer guarding the base because nobody gave him anything else: his men are the reserve
	return sq.objective.get("kind", "") == "home" and sq.role == "defense" and not sq.gathering and not sq.locked


static func tick(team: int, delta: float) -> void:
	_t[team] += delta
	if _t[team] < EVERY:
		return
	_t[team] = 0.0
	var harvs: Array = G.units.filter(func(u): return u.team == team and u.alive and u.kind == "harvester")
	_warn_loss(team, harvs.size())
	if not G.Features.on("protect_harvesters") or harvs.is_empty():
		return
	var hq = G.nearest_building(team, "hq", Vector3.ZERO)
	if hq == null:
		return
	var home_n := 0
	var cand: Array = []
	for u in G.units:
		if u.team != team or not u.alive or u.weapon == "" or u.kind == "harvester":
			continue
		if u.guard_of == null and u.position.distance_to(hq.position) <= HOME_RADIUS:
			home_n += 1
		if free_unit(u, team) and not (u.squad != null and u.squad.led()):   # officers guard with whole squads
			cand.append(u)
	if cand.is_empty():
		return
	var need: Array = []
	for h in harvs:
		var have: int = guards_of(h)
		if have < PER_HARVESTER:
			need.append([have, h])
	need.sort_custom(func(a, b): return a[0] < b[0])
	for e in need:
		var h = e[1]
		var slots: int = PER_HARVESTER - int(e[0])
		var squad_pick = null
		while slots > 0 and not cand.is_empty():
			var best = null
			var bs := INF
			for u in cand:
				# nearest first; fellow members of the squad already sent come before strangers; vehicles before men
				var s: float = u.position.distance_to(h.position)
				if squad_pick != null and u.squad == squad_pick:
					s -= 1000.0
				elif G.squad_class(u) == "vehicle":
					s -= 15.0
				if s < bs:
					bs = s
					best = u
			cand.erase(best)
			if best.position.distance_to(hq.position) <= HOME_RADIUS:
				if home_n - 1 < MIN_HOME:
					continue   # this one stays: the base keeps its guard
				home_n -= 1
			G.issue(team, {"type": "guard", "units": [best], "target": h, "auto": true, "from_squad": true})
			if best.guard_of == h:
				best.auto_guard = true
				assigned_count += 1
				slots -= 1
				if squad_pick == null:
					squad_pick = best.squad
				_say(team, best, h, harvs.find(h) + 1)
		if cand.is_empty():
			break


## One plain log line per harvester (player team only): "Alpha squad is escorting Harvester 1".
static func _say(team: int, u, h, n: int) -> void:
	if team != G.PLAYER or G.hud == null:
		return
	if G.time - float(_said.get(h, -INF)) < MSG_GAP:
		return
	_said[h] = G.time
	var who: String = "%s squad" % u.squad.name if u.squad != null else "A %s" % str(u.stats["name"])
	G.hud.alert("%s is escorting Harvester %d." % [who, n], Color(0.75, 0.9, 1.0), h.position, "report")


## The player lost a harvester (count dropped, a refinery still stands): say it at once, with the fix.
static func _warn_loss(team: int, count: int) -> void:
	var prev: int = _last_harv[team]
	_last_harv[team] = count
	if team != G.PLAYER or G.hud == null or prev < 0 or count >= prev:
		return
	if G.count_buildings(team, "refinery", true) > 0:
		var cost: int = int(G.UNITS["harvester"]["cost"])
		G.hud.alert("Harvester lost. Build another ($%d) from UNITS: the refinery needs crystals." % cost, Color(1.0, 0.6, 0.3), Vector3.INF, "harvester_lost")
