# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #181: mixed companies. Tanks and other vehicles squad up WITH infantry (about one rifle or rocket man
## per tank, at least two): tanks are the punch, infantry the screen and the eyes. A pure infantry squad is still
## allowed (home guard, hill garrisons). Team-neutral: the same rules for the enemy general and the Autopilot.
## Switch "mixed_companies" (F4) off = the old rule (squads form by class only).
## Decision (DECISIONS.md): the officer is picked from the infantry, so the slow part leads and sets the pace.

const EVERY := 4.0              # s between top-up passes
const MIN_INFANTRY := 2         # a company with any vehicle wants at least this many infantry
const PER_TANK := 1.0           # ...and about this many per vehicle
const MAX_VEHICLES := 4         # room is left for infantry in a squad of MAX_MEMBERS
const STATION := 9.0            # m: idle infantry further than this from their vehicles walk back to them
const SCREEN := 4.0             # m: on contact idle infantry step this far in front of the vehicles
const FOE_RANGE := 22.0         # foes this close to the company centre = contact
const POOL_RANGE := 70.0        # m: top-up takes free infantry from this far
const SPARE_MIN := 3            # a pure infantry squad is never stripped below this many men
static var topped := 0          # men added by the top-up (tests)


static func on() -> bool:
	return G.Features.on("mixed_companies")


static func reset() -> void:
	topped = 0


## Counts of a squad's living members: {"veh", "inf", "sup"}.
static func counts(alive: Array) -> Dictionary:
	var c := {"veh": 0, "inf": 0, "sup": 0}
	for m in alive:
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
	if not on():
		return alive.all(func(m): return G.squad_class(m) == cls)
	var k := kind_of(alive)
	if k == "support" or cls == "support":
		return k == "support" and cls == "support"
	var c := counts(alive)
	if k == "infantry":
		return cls == "infantry"
	if cls == "vehicle":
		return c["veh"] < MAX_VEHICLES
	return c["inf"] < want_infantry(c["veh"])   # infantry: only while the company still misses some


## Production hint for both generals: true when new vehicles would leave too few infantry to man companies.
static func infantry_short(team: int) -> bool:
	if not on():
		return false
	var veh := 0
	var inf := 0
	for u in G.units:
		if u.team != team or not u.alive or u.weapon == "" or u.kind == "harvester" or u.kind == "hunter":
			continue
		match G.squad_class(u):
			"vehicle": veh += 1
			"infantry": inf += 1
	for k in G.queues[team]["factory"]:
		if G.UNITS[k]["armor"] == "vehicle" and G.UNITS[k]["weapon"] != "":
			veh += 1
	for k in G.queues[team]["barracks"]:
		if G.UNITS[k]["weapon"] != "":
			inf += 1
	return inf < want_infantry(veh)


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
	for m in alive:
		if G.squad_class(m) != "infantry" or m.order != "idle" or m.hold_ground or m.garrison or m.hill_post >= 0:
			continue
		var d := Vector2(m.position.x - vc.x, m.position.z - vc.z).length()
		if foe != null:
			var spot := vc + dir * SCREEN
			if m.position.distance_to(spot) > STATION * 0.6:
				go.append([m, spot + Vector3(-dir.z, 0.0, dir.x) * (float(go.size() % 4) - 1.5) * 1.6])
		elif d > STATION:
			go.append([m, vc])
	for e in go:
		var p: Vector3 = G.cell_center(G.nearest_open(G.cell_of(e[1])))
		G.issue(sq.team, {"type": "move", "units": [e[0]], "pos": p, "from_squad": true})
