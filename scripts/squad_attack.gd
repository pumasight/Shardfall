# Shardfall - GPL-3.0-or-later
## Job change #180: a squad under attack is SHOWN (one pulse, then a steady marker while in contact) and, when
## nobody answers within a short wait, REINFORCED by nearby free squads. Same rules for both teams.
## The pulse and marker are display only; the reinforcement sends ordinary amove orders (from_squad) via G.issue.
const CALM := 20.0          # seconds without a hit before the next hit counts as a NEW attack (and pulses again)
const CONTACT := 4.0        # the marker stays while the last hit is younger than this
const PULSE_LIFE := 1.2     # the single attention pulse expands and fades over this long (never repeats)
const DEFAULT_WAIT := 10.0  # seconds the player has to answer before help is sent
const MAX_SQUADS := 2       # most helper squads per call for help (1 when doctrine is Cautious)
const NEAR := 90.0          # helper squads must be this close to the attacked squad

## squad -> {"first": time of this attack's first hit, "last": time of last hit, "foes": enemies near,
##           "answered": bool, "sent": bool, "pos": Vector3}
static var state := {}
static var wait_override := -1.0   # tests set this; < 0 = use the F4 option


static func reset() -> void:
	state.clear()


## Seconds before help is sent; 0 = switched off (F4 "Reinforce squads that are not answered").
static func wait() -> float:
	if wait_override >= 0.0:
		return wait_override
	return DEFAULT_WAIT if G.Features.on("squad_reinforce") else 0.0


## Called from G.notify_attacked for every hit on a unit.
static func on_hit(victim, attacker) -> void:
	if victim.is_building or victim.squad == null or not is_instance_valid(attacker) or attacker.team == victim.team:
		return
	var sq = victim.squad
	var now: float = G.time
	var st: Dictionary = state.get(sq, {})
	var fresh: bool = st.is_empty() or now - float(st["last"]) > CALM
	if fresh:
		st = {"first": now, "last": now, "foes": 1, "answered": false, "sent": false, "pos": victim.position}
		state[sq] = st
		if sq.team == G.PLAYER and G.hud != null:
			G.hud.alert("%s is under attack" % _who(sq), Color(1.0, 0.55, 0.3), victim.position, "support_request")
	st["last"] = now
	st["pos"] = victim.position


static func _who(sq) -> String:
	return "%s squad" % sq.name


## True while the squad is in contact: used by the overlay for the steady marker.
static func in_contact(sq) -> bool:
	var st: Dictionary = state.get(sq, {})
	return not st.is_empty() and G.time - float(st["last"]) < CONTACT


## 0..1 progress of the single pulse (1 = finished or none).
static func pulse_progress(sq) -> float:
	var st: Dictionary = state.get(sq, {})
	if st.is_empty():
		return 1.0
	return clampf((G.time - float(st["first"])) / PULSE_LIFE, 0.0, 1.0)


## The player (or a test) answered: any direct order to the squad's units, Y/N, selecting a member.
static func answered(units: Array) -> void:
	for sq in state:
		if sq.members.any(func(m): return units.has(m)):
			state[sq]["answered"] = true


## Once a second from G.tick (per team): send help for attacks nobody answered.
static func tick(team: int) -> void:
	for sq in state.keys():
		if sq.team != team:
			continue
		var st: Dictionary = state[sq]
		if sq.living().is_empty() or G.time - float(st["last"]) > CALM * 3.0:
			state.erase(sq)
			continue
		if st["sent"] or st["answered"]:
			continue
		var w := wait()
		if w <= 0.0 or G.time - float(st["first"]) < w or not in_contact(sq):
			continue
		if _answered_now(sq):
			st["answered"] = true
			continue
		st["sent"] = true
		_reinforce(sq, st)


static func _answered_now(sq) -> bool:
	if sq.locked:
		return true
	var st = G.staff[sq.team]
	if st != null and not st.pending.is_empty() and st.pending.get("sq") == sq:
		return true   # a Y/N question about this squad is open: the player is being asked
	if sq.team == G.PLAYER and G.world != null:
		for e in G.world.selected:
			if is_instance_valid(e) and not e.is_building and e.squad == sq:
				return true
	return false


## Free men of other squads (not the base guard minimum, not escorts, not under orders), nearest squad first.
static func helpers(sq, c: Vector3) -> Array:
	var team: int = sq.team
	var hq = G.nearest_building(team, "hq", Vector3.ZERO)
	var home_n := 0
	if hq != null:
		for u in G.units:
			if u.team == team and u.alive and u.weapon != "" and u.kind != "harvester" and u.guard_of == null \
					and u.position.distance_to(hq.position) <= G.HarvGuard.HOME_RADIUS:
				home_n += 1
	var squads: Array = []
	for o in G.squads[team]:
		if o == sq or o.locked or o.gathering:
			continue
		var free: Array = o.living().filter(func(m): return G.HarvGuard.free_unit(m, team) and m.position.distance_to(c) <= NEAR)
		if free.is_empty():
			continue
		var d := INF
		for m in free:
			d = minf(d, m.position.distance_to(c))
		squads.append([d, o, free])
	squads.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for e in squads:
		var keep: Array = []
		for m in e[2]:
			if hq != null and m.position.distance_to(hq.position) <= G.HarvGuard.HOME_RADIUS:
				if home_n - 1 < G.HarvGuard.MIN_HOME:
					continue   # the base keeps its guard
				home_n -= 1
			keep.append(m)
		if not keep.is_empty():
			out.append([e[1], keep])
	return out


static func _reinforce(sq, st: Dictionary) -> int:
	var c: Vector3 = st["pos"]
	var foes := 0
	for u in G.units_near(c, 25.0):
		if u.team != sq.team and u.alive:
			foes += 1
	st["foes"] = foes
	var cap := MAX_SQUADS
	var stf = G.staff[sq.team]
	if stf != null and not stf.doctrine_sends():
		cap = 1
	var sent := 0
	var squads := 0
	for e in helpers(sq, c):
		if squads >= cap or (sent >= maxi(foes, 2) and squads > 0):
			break
		G.issue(sq.team, {"type": "amove", "units": e[1], "pos": c, "from_squad": true, "auto": true})
		e[0].last_decision = "reinforcing %s (no answer)" % sq.name
		if sq.team == G.PLAYER and G.hud != null:
			G.hud.alert("%s is reinforcing %s (no answer)" % [e[0].name, sq.name], Color(1.0, 0.85, 0.4), c, "support_request")
		sent += e[1].size()
		squads += 1
	sq.last_decision = "no answer: %d men from %d squad(s) sent to help" % [sent, squads]
	return sent
