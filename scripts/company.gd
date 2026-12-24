# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #181: mixed companies. Tanks and other vehicles squad up WITH infantry (about one rifle or rocket man
## per tank, at least two): tanks are the punch, infantry the screen and the eyes. A pure infantry squad is still
## allowed (home guard, hill garrisons). Team-neutral: the same rules for the enemy general and the Autopilot.
## Switch "mixed_companies" (F4) off = the old rule (squads form by class only).
## Decision (DECISIONS.md): the officer is picked from the infantry, so the slow part leads and sets the pace.

const PLAYER_POST_SECS := G.POSTED_SECS   # s a man the player posted is left alone by the escort-follow (#185)
const EVERY := 4.0              # s between top-up passes
const MIN_INFANTRY := 2         # a company with any vehicle wants at least this many infantry
const PER_TANK := 1.0           # ...and about this many per vehicle
const MAX_VEHICLES := 4         # room is left for infantry in a squad of MAX_MEMBERS
const STATION := 9.0            # m: idle infantry further than this from their vehicles walk back to them
const SCREEN := 4.0             # m: on contact idle infantry step this far in front of the vehicles
const FOE_RANGE := 22.0         # foes this close to the company centre = contact
const POOL_RANGE := 70.0        # m: top-up takes free infantry from this far
const INFANTRY_CAP := 7        # most infantry in a squad or company; tanks do not count
const CALM := 90.0              # s without a building hit before the build target goes back to normal
const TANKS_NORMAL := 1         # tanks wanted per harvester
const TANKS_ATTACKED := 2       # ...after the base was attacked
const SPARE_MIN := 3            # a pure infantry squad is never stripped below this many men
static var attacked_t := [-INF, -INF]   # team -> game time of the last hit on one of its buildings
static var _mode := [1, 1]
static var topped := 0          # men added by the top-up (tests)


static func on() -> bool:
	return G.Features.on("mixed_companies")


static func reset() -> void:
	topped = 0
	attacked_t = [-INF, -INF]
	_mode = [1, 1]


## Counts of a squad's living members: {"veh", "inf", "sup", "med"}. Medics (Tim 2026-12-24) ride along:
## they take no soldier's place and do not change what kind of squad it is.
static func counts(alive: Array) -> Dictionary:
	var c := {"veh": 0, "inf": 0, "sup": 0, "med": 0}
	for m in alive:
		if m.kind == "medic":
			c["med"] += 1
			continue
		match G.squad_class(m):
			"vehicle": c["veh"] += 1
			"support": c["sup"] += 1
			_: c["inf"] += 1
	return c


## "mixed", "vehicle", "infantry" or "support" (empty squad: "infantry").
static func kind_of(alive: Array) -> String:
	var c := counts(alive)
	if c["sup"] > 0:
		return "support"
	if c["veh"] > 0:
		return "mixed" if c["inf"] > 0 else "vehicle"
	return "infantry"


## How many infantry a company with this many vehicles wants.
static func want_infantry(vehicles: int) -> int:
	return 0 if vehicles <= 0 else maxi(MIN_INFANTRY, int(ceil(PER_TANK * vehicles)))


## Infantry still missing from a squad's company (0 for pure infantry / support squads).
static func need(alive: Array) -> int:
	var c := counts(alive)
	if c["sup"] > 0 or c["veh"] == 0:
		return 0
	return maxi(0, want_infantry(c["veh"]) - c["inf"])


## May unit `u` join a squad whose living members are `alive` (non-empty, below the size cap)?
static func can_take(alive: Array, u) -> bool:
	var cls: String = G.squad_class(u)
	if cls != "vehicle" and foot(alive) >= INFANTRY_CAP:
		return false   # at most INFANTRY_CAP men; the extra ones form another squad with its own officer
	if not on():
		return alive.size() < 8 and alive.all(func(m): return G.squad_class(m) == cls)
	var k := kind_of(alive)
	if k == "support" or cls == "support":
		return k == "support" and cls == "support"
	var c := counts(alive)
	if k == "infantry":
		return cls == "infantry"
	if cls == "vehicle":
		return c["veh"] < MAX_VEHICLES
	return c["inf"] < want_infantry(c["veh"])   # infantry: only while the company still misses some


## Army mix to BUILD (both generals, team-neutral): one tank per harvester, everything else infantry; after a
## building of the team was hit the target is two per harvester until CALM seconds pass without a hit.
static func tanks_per_harvester(team: int) -> int:
	return TANKS_ATTACKED if G.time - attacked_t[team] < CALM else TANKS_NORMAL


static func harvesters(team: int) -> int:
	var n := 0
	for u in G.units:
		if u.team == team and u.alive and u.kind == "harvester":
			n += 1
	return n


static func tank_target(team: int) -> int:
	return maxi(1, harvesters(team)) * tanks_per_harvester(team)


## Armed vehicles of the team, built and queued.
static func vehicles(team: int) -> int:
	var veh := 0
	for u in G.units:
		if u.team == team and u.alive and u.weapon != "" and u.kind != "hunter" and G.squad_class(u) == "vehicle":
			veh += 1
	for k in G.queues[team]["factory"]:
		if G.UNITS[k]["armor"] == "vehicle" and G.UNITS[k]["weapon"] != "":
			veh += 1
	return veh


## True when the factory should build another armed vehicle (the rest of the army is infantry).
static func want_vehicle(team: int) -> bool:
	return not on() or vehicles(team) < tank_target(team)


## A building of `team` was hit: the two-tanks-per-harvester window opens (G.notify_attacked).
static func note_attacked(team: int) -> void:
	attacked_t[team] = G.time


## Infantry-like members (infantry and support men) of a squad: the number the cap counts.
static func foot(alive: Array) -> int:
	var c := counts(alive)
	return c["inf"] + c["sup"]


## "5 of 7" for the squad panel.
static func cap_text(alive: Array) -> String:
	return "%d of %d" % [foot(alive), INFANTRY_CAP]


## The squad centre of its vehicles (where the company's punch is).
static func _vehicle_centre(alive: Array) -> Vector3:
	var s := Vector3.ZERO
	var n := 0
	for m in alive:
		if G.squad_class(m) == "vehicle":
			s += m.position
			n += 1
	return s / float(n) if n > 0 else Vector3.ZERO


## Called every game tick for a team: tops up companies that miss infantry.
static func tick(team: int, delta: float) -> void:
	if not on():
		return
	var per := tanks_per_harvester(team)
	if per != _mode[team]:
		_mode[team] = per
		if false and team == G.PLAYER and G.hud != null:
			G.hud.message("Base attacked: building 2 tanks per harvester" if per == TANKS_ATTACKED else "Calm again: building 1 tank per harvester", Color(0.8, 0.9, 1.0))
	if fposmod(G.time, EVERY) >= delta:   # stateless timer: saves and replays stay identical
		return
	for sq in G.squads[team]:
		var alive: Array = sq.living()
		if sq.locked or alive.is_empty() or alive.size() >= sq.MAX_MEMBERS:
			continue
		var missing := need(alive)
		if missing <= 0:
			continue
		var c := _vehicle_centre(alive)
		for u in _pool(team, c, sq):
			if missing <= 0 or sq.living().size() >= sq.MAX_MEMBERS:
				break
			sq.add(u)
			topped += 1
			missing -= 1
			if u.position.distance_to(c) > STATION:
				G.issue(team, {"type": "move", "units": [u], "pos": c, "from_squad": true})


## Free infantry near `c`, nearest first: loose ones, then spare men of pure infantry squads.
static func _pool(team: int, c: Vector3, into) -> Array:
	var out: Array = []
	for u in G.units:
		if u.team != team or not u.alive or G.squad_class(u) != "infantry" or u.squad == into:
			continue
		if u.position.distance_to(c) > POOL_RANGE or not G.HarvGuard.free_unit(u, team):
			continue
		var s = u.squad
		if s != null:
			var al: Array = s.living()
			if kind_of(al) != "infantry" or al.size() <= SPARE_MIN:
				continue
		out.append(u)
	out.sort_custom(func(a, b): return a.position.distance_to(c) < b.position.distance_to(c))
	return out


## Squad think (about once a second): idle infantry keep station near their vehicles; on contact they screen
## in front of them (tanks fire from behind). Orders carry from_squad so the squad keeps its role.
static func station(sq) -> void:
	if not on() or sq.locked:
		return
	var alive: Array = sq.living()
	if kind_of(alive) != "mixed":
		return
	var vc := _vehicle_centre(alive)
	var foe = G.find_enemy(sq.team, vc, FOE_RANGE, false)
	var dir := Vector3.ZERO
	if foe != null:
		dir = (foe.position - vc)
		dir.y = 0.0
		dir = dir.normalized()
	var go: Array = []
	# Vehicles still driving to an order: infantry that got there first wait for them (no walking back).
	var moving := false
	for m in alive:
		if G.squad_class(m) == "vehicle" and m.order != "idle":
			moving = true
	for m in alive:
		if G.squad_class(m) != "infantry" or m.order != "idle" or m.hold_ground or m.garrison or m.hill_post >= 0 \
				or G.time - m.last_order_t < PLAYER_POST_SECS:
			continue   # #185: a man the player posted stays where the player put him for a while
		var d := Vector2(m.position.x - vc.x, m.position.z - vc.z).length()
		if foe != null:
			var spot := vc + dir * SCREEN
			if m.position.distance_to(spot) > STATION * 0.6:
				go.append([m, spot + Vector3(-dir.z, 0.0, dir.x) * (float(go.size() % 4) - 1.5) * 1.6])
		elif d > STATION and not moving:
			go.append([m, vc])
	for e in go:
		var p: Vector3 = G.cell_center(G.nearest_open(G.cell_of(e[1])))
		G.issue(sq.team, {"type": "move", "units": [e[0]], "pos": p, "from_squad": true, "auto": true})
