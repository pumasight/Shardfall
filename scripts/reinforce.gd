# Shardfall - GPL-3.0-or-later
# Job change #188 part B: reinforcement priority. Forward squads (the isolated, thin ones) are filled first, the base
# defence last. Spare men above the base minimum gather at a STAGING point behind the squad and go in together (no
# trickle). A squad that is losing badly pulls back to the staging point and merges. While the base is under attack
# (and for HOLD_FLIP seconds after) the order flips: base first. Team-neutral: the AI uses it through the same call.
# State is transient like SquadAttack/HillGarrison; everything runs on game time and the unit list order (deterministic).
extends RefCounted

const THINK_EVERY := 2.0        # s between decisions
const BASE_RADIUS := 36.0       # m from the nearest own building: a unit this close is "base defence"
const BASE_MIN_DEFAULT := 3     # units the base keeps (the player can change it with G.issue {"type":"base_min"})
const BASE_MIN_ATTACKED_X := 2  # the base minimum is multiplied by this while the base is under attack
const BASE_MIN_MAX := 12
const FORWARD_DIST := 40.0      # m from the HQ: a squad this far out is "forward"
const ISOLATED_DIST := 20.0     # m (10 cells): friends this close to a squad make it less isolated
const STAGING_BACK := 14.0      # m (7 cells) behind the squad, on the safe side
const STAGING_NEAR := 5.0       # m: the group counts as gathered when this close to the staging point
const RALLY_NEAR := 20.0        # m: a new man whose rally point is this close to a squad joins it
const GROUP_MIN := 3            # reinforcements go in as a group of at least this many
const GATHER_MAX := 45.0        # s a group waits for stragglers
const WIPE_FRAC := 0.4          # a squad below this share of its peak strength falls back and merges
const HOLD_FLIP := 30.0         # s after the last hit on the base before the order returns to forward-first
const DANGER_R := 16.0          # m: a known enemy this close to a spare's route makes it detour
const DETOUR := 30.0            # m the detour bends away from the danger
const EXCLUDED_KINDS := ["scout", "airscout", "sniper", "spy", "sensor", "lure", "bomber"]

static var base_min := [BASE_MIN_DEFAULT, BASE_MIN_DEFAULT]
static var mission := [{}, {}]   # team -> {sq, group, staging, t0}
static var _t := [0.0, 0.0]
static var sent_groups := 0     # groups that went in (tests)
static var merges := 0          # squads that pulled back to merge (tests)
static var log_lines: Array = []   # short decision lines (tests / debug)


static func reset() -> void:
	base_min = [BASE_MIN_DEFAULT, BASE_MIN_DEFAULT]
	mission = [{}, {}]
	_t = [0.0, 0.0]
	sent_groups = 0
	merges = 0
	log_lines = []


## True while the base counts as under attack: a hit on a building and HOLD_FLIP seconds after it.
static func base_first(team: int) -> bool:
	return G.time - G.Company.attacked_t[team] < HOLD_FLIP


static func min_now(team: int) -> int:
	var m: int = base_min[team]
	return m * BASE_MIN_ATTACKED_X if base_first(team) else m


static func _home(team: int):
	return G.nearest_building(team, "hq", Vector3.ZERO)


static func _excluded(u) -> bool:
	return EXCLUDED_KINDS.has(u.kind)


## A squad the module may reinforce: forward, has a peak size, not excluded and not marked "alone on purpose".
static func is_forward(sq, home: Vector3) -> bool:
	if sq.alone_on_purpose or sq.locked or sq.role == "defense":
		return false
	var alive: Array = sq.living()
	if alive.is_empty() or alive.all(func(m): return _excluded(m)):
		return false
	return sq._centre().distance_to(home) >= FORWARD_DIST


## A new unit made at the base does not join a far-away forward squad on its own (it would stand at the base as a
## "member"): it forms or joins base defence, and the staged group below takes it forward when it is needed.
static func skip_join(sq, u) -> bool:
	if not G.Features.on("reinforce") or u.team != sq.team:
		return false
	if u.order == "move" and u.goal.distance_to(sq._centre()) <= RALLY_NEAR:
		return false   # the rally point is where this squad stands: he is on his way there already
	var home = _home(sq.team)
	var b = G.nearest_building(sq.team, "", u.position)
	return home != null and b != null and b.position.distance_to(u.position) <= BASE_RADIUS \
		and is_forward(sq, home.position)


static func strength(sq) -> float:
	return float(sq.living().size()) / float(maxi(sq._peak, 1))


## Higher = reinforce first: thin, isolated (few friends near, close to the enemy).
static func score(sq) -> float:
	var c: Vector3 = sq._centre()
	var friends := 0
	for u in G.units_near(c, ISOLATED_DIST):
		if u.team == sq.team and u.alive and u.squad != sq and u.weapon != "":
			friends += 1
	var enemy_d := 150.0
	for b in G.buildings:
		if is_instance_valid(b) and b.alive and b.team != sq.team:
			enemy_d = minf(enemy_d, b.position.distance_to(c))
	return (1.0 - strength(sq)) * 50.0 + clampf(1.0 - float(friends) / 6.0, 0.0, 1.0) * 30.0 \
		+ clampf(1.0 - enemy_d / 150.0, 0.0, 1.0) * 20.0


## Base-defence men above the base minimum, nearest to `p` first.
static func spares(team: int, p: Vector3) -> Array:
	var home = _home(team)
	if home == null:
		return []
	var base: Array = []
	for u in G.units:
		if u.team != team or not u.alive or _excluded(u) or not G.HarvGuard.free_unit(u, team):
			continue
		if u.squad != null and (is_forward(u.squad, home.position) or u.squad.alone_on_purpose):
			continue
		var b = G.nearest_building(team, "", u.position)
		if b != null and b.position.distance_to(u.position) <= BASE_RADIUS:
			base.append(u)
	var keep := min_now(team)
	if base.size() <= keep:
		return []
	# the ones nearest the base centre stay; the extra ones nearest the target go
	base.sort_custom(func(a, b2): return a.position.distance_to(p) < b2.position.distance_to(p))
	return base.slice(0, base.size() - keep)


## Staging point: STAGING_BACK behind the squad, away from the nearest known foe (toward home when none is known).
static func staging(sq) -> Vector3:
	var c: Vector3 = sq._centre()
	var dir := Vector3.ZERO
	var foe = G.find_enemy(sq.team, c, 60.0, false)
	if foe != null:
		dir = c - foe.position
	if dir.length() < 0.1:
		dir = sq._home() - c
	dir.y = 0.0
	dir = dir.normalized()
	return G.cell_center(G.nearest_open(G.cell_of(c + dir * STAGING_BACK)))


## Safe route: one detour point when a known enemy sits near the straight line, else the destination alone.
static func route(team: int, from: Vector3, to: Vector3) -> Array:
	var d := to - from
	d.y = 0.0
	for i in range(1, 5):
		var s := from + d * (float(i) / 5.0)
		for u in G.units_near(s, DANGER_R):
			if u.team != team and u.alive and G.team_sees(team, u.position):
				return [_bend(from, to, d, u.position), to]
		for b in G.buildings:
			if is_instance_valid(b) and b.alive and b.team != team and b.position.distance_to(s) < DANGER_R \
					and G.team_sees(team, b.position):
				return [_bend(from, to, d, b.position), to]
	return [to]


static func _bend(from: Vector3, to: Vector3, d: Vector3, danger: Vector3) -> Vector3:
	var side := Vector3(-d.z, 0.0, d.x).normalized()
	var mid := (from + to) * 0.5
	if (danger - mid).dot(side) > 0.0:
		side = -side
	return G.cell_center(G.nearest_open(G.cell_of(mid + side * DETOUR)))


static func _send(team: int, units: Array, from: Vector3, to: Vector3) -> void:
	var pts := route(team, from, to)
	for i in pts.size():
		G.issue(team, {"type": "move", "units": units, "pos": pts[i], "from_squad": true, "auto": true, "append": i > 0})


static func tick(team: int, delta: float) -> void:
	if not G.Features.on("reinforce"):
		return
	_t[team] += delta
	if _t[team] < THINK_EVERY:
		return
	_t[team] = 0.0
	var home = _home(team)
	if home == null:
		mission[team] = {}
		return
	var m: Dictionary = mission[team]
	if not m.is_empty():
		_run(team, m)
		return
	if base_first(team):
		return   # the base comes first while it is (or was just) attacked
	var best = null
	var best_s := 0.0
	for sq in G.squads[team]:
		if not is_forward(sq, home.position) or sq._peak < GROUP_MIN or sq.living().size() >= sq._peak:
			continue
		var s := score(sq)
		if s > best_s:
			best_s = s
			best = sq
	if best == null:
		return
	var st := staging(best)
	var pool := spares(team, st)
	var alive: Array = best.living()
	var group: Array = []
	var want: int = mini(best._peak - alive.size(), best.MAX_MEMBERS - alive.size())
	for u in pool:
		if group.size() >= want:
			break
		if G.Company.can_take(alive + group, u):
			group.append(u)
	var wiped: bool = strength(best) < WIPE_FRAC
	if group.is_empty() or (group.size() < GROUP_MIN and not wiped):
		return   # no trickle: wait for a group (a squad about to be wiped takes what there is)
	for u in group:
		_send(team, [u], u.position, st)
	mission[team] = {"sq": best, "group": group, "staging": st, "t0": G.time, "merge_t": -INF}
	if team == G.PLAYER and G.hud != null:
		G.hud.message("%s: %d men gather behind it to reinforce." % [best.name, group.size()], Color(0.7, 0.9, 1.0))
	log_lines.append("t=%d team=%d gather %d for %s (score %.0f)" % [int(G.time), team, group.size(), best.name, best_s])


static func _run(team: int, m: Dictionary) -> void:
	var sq = m["sq"]
	var group: Array = m["group"].filter(func(u): return is_instance_valid(u) and u.alive)
	m["group"] = group
	if group.is_empty() or sq.living().is_empty() or base_first(team):
		mission[team] = {}   # nothing to send / nobody to reinforce / the base needs them (they idle where they stand)
		return
	var st: Vector3 = m["staging"]
	# a squad losing badly falls back to the staging point and merges instead of fighting on alone
	if strength(sq) < WIPE_FRAC and G.time - m["merge_t"] > 6.0:
		m["merge_t"] = G.time
		merges += 1
		_send(team, sq.living(), sq._centre(), st)
		if team == G.PLAYER and G.hud != null:
			G.hud.message("%s pulls back to merge with the reinforcements." % sq.name, Color(1.0, 0.85, 0.4))
	var gathered := 0
	for u in group:
		if u.position.distance_to(st) <= STAGING_NEAR:
			gathered += 1
	var enough: bool = gathered >= mini(group.size(), GROUP_MIN) and gathered * 2 >= group.size()
	if not (enough or G.time - m["t0"] > GATHER_MAX or gathered == group.size()):
		return
	var tgt: Vector3 = sq._centre()
	var joined: Array = []
	for u in group:
		if G.Company.can_take(sq.living(), u):
			sq.add(u)
			joined.append(u)
	if not joined.is_empty():
		G.issue(team, {"type": "amove", "units": joined, "pos": tgt, "from_squad": true, "auto": true})
		sent_groups += 1
		sq.last_decision = "reinforced by %d" % joined.size()
		if team == G.PLAYER and G.hud != null:
			G.hud.message("Reinforcing %s squad." % sq.name, Color(0.7, 0.9, 1.0))
		log_lines.append("t=%d team=%d joined %d to %s" % [int(G.time), team, joined.size(), sq.name])
	mission[team] = {}
