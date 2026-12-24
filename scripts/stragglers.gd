# Shardfall - GPL-3.0-or-later
extends RefCounted
## Tim 2026-12-24: idle fighters who belong to no squad join one with room, and walk over to it.
## Same rule for both teams. A man the player just ordered somewhere is left there for ORDER_QUIET seconds.

const EVERY := 3.0          # game seconds between looks
const IDLE_SECS := 12.0     # idle this long before he is taken in, so passing pauses do not count
const ORDER_QUIET := 60.0   # s after a direct order before an idle man is taken back into a squad
static var _t := [0.0, 0.0]


static func _loose(u, team: int) -> bool:
	return u.alive and u.team == team and u.squad == null and (u.weapon != "" or u.kind == "medic") and u.kind != "harvester" and u.kind != "hunter" \
		and u.order == "idle" and u.target == null and u.guard_of == null and u.waypoints.is_empty() and u.patrol.is_empty() \
		and u.plan.is_empty() and not u.hold_ground and not u.garrison and u.hill_post < 0 and u.riding == null \
		and u.ferry_goal == null and not u.deployed and not u.retreating and not u.auto_fixing and not u.convalescing


static func tick(team: int, delta: float) -> void:
	_t[team] += delta
	if _t[team] < EVERY:
		return
	var step: float = _t[team]
	_t[team] = 0.0
	for u in G.units_of(team):
		if not _loose(u, team) or G.time - u.last_order_t < ORDER_QUIET:
			u.loose_t = 0.0
			continue
		u.loose_t += step
		if u.loose_t >= IDLE_SECS:
			u.loose_t = 0.0
			take_in(u)


static func take_in(u) -> void:
	G.join_squad(u)   # picks the nearest squad with room, or starts one
	var sq = u.squad
	if sq == null or sq.leader == null or sq.leader == u:
		return
	var lead = sq.leader
	if not lead.patrol.is_empty():
		G.issue(u.team, {"type": "patrol", "units": [u], "points": lead.patrol.duplicate(), "loop": lead.patrol_loop, "auto": true, "from_squad": true})
	elif u.position.distance_to(lead.position) > sq.OBJECTIVE_RADIUS:
		G.issue(u.team, {"type": "move", "units": [u], "pos": lead.position, "auto": true, "from_squad": true})
