# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #19 hunter-killer: a fast, fragile raider with an automatic mission. When idle it picks the
## best enemy target it can SEE (own team's vision only, same rule for every team) in priority order
## sensors > medics > artillery > harvesters, runs it down and ignores every other fight. When hurt it
## flees home (like the scout) and returns once repaired. A player order always wins; when the order ends
## the hunter goes back to hunting. Mission key (E) narrows the priority to one target type.
## With nothing in sight it prowls toward the crystal field farthest from its own Command Center
## (public map knowledge, so no vision cheat).

const MISSIONS := ["auto", "sensor", "artillery", "harvester", "medic"]
const KINDS := {"sensor": ["sensor"], "artillery": ["mortar"], "harvester": ["harvester"], "medic": ["medic"]}
const AUTO_ORDER := ["sensor", "medic", "artillery", "harvester"]
const FLEE_HP := 0.4       # share of max HP: below it the hunter runs home
const RESUME_HP := 0.9     # and comes back at this share
const PROWL_REPICK := 12.0 # s between choosing a new prowl spot
const MAX_PER_TEAM := 3


## Seen enemy units of the kinds for mission slot `slot` (a key of KINDS), nearest first-hand list.
static func _seen(team: int, p: Vector3, kinds: Array) -> Array:
	var out: Array = []
	for u in G.units:
		if not is_instance_valid(u) or not u.alive or u.team == team or not u.kind in kinds:
			continue
		var ok: bool = u.visible if team == G.PLAYER and not G.FAIR_UNITS else G.side_sees(team, u.position, u.radius)
		if ok:
			out.append(u)
	out.sort_custom(func(a, b): return a.position.distance_squared_to(p) < b.position.distance_squared_to(p))
	return out


## The best target for hunter `h`, or null. The chosen mission type comes first, then the automatic order.
static func pick_target(h):
	if G.Truce.active:
		return null
	var slots: Array = []
	if h.hk_mission != "auto":
		slots.append(h.hk_mission)
	for s in AUTO_ORDER:
		if not s in slots:
			slots.append(s)
	for s in slots:
		var list: Array = _seen(h.team, h.position, KINDS[s])
		if not list.is_empty():
			return list[0]
	return null


## One think tick (0.25 s) for hunter `h`. Returns nothing; sets orders through the unit's own commands.
static func think(h) -> void:
	var hb = h._home_base()
	var frac: float = h.hp / h.max_hp
	if h.hk_fleeing:
		if frac >= RESUME_HP:
			h.hk_fleeing = false
		elif hb != null and h.order == "idle" and h.position.distance_to(hb.position) > 9.0:
			h._retreat()
			return
		elif h.order == "idle" and h.hurt_t <= 0.0:
			h.hp = minf(h.max_hp, h.hp + h.max_hp * h.REPAIR_RATE * 0.25 * 3.0)   # parked at home: patched up
			return
		else:
			return
	if frac < FLEE_HP and not h.hold_ground:
		h.hk_fleeing = true
		h.hk_pick = null
		h.target = null
		if hb != null:
			h._retreat()
		return
	if h.retreating:
		return
	# Only act when the player has not given an order that is still running.
	if h.order == "attack":
		if h.target != null and h.target == h.hk_pick and is_instance_valid(h.target) and h.target.alive:
			return   # our own hunt is going on
		if h.target == null or not is_instance_valid(h.target) or not h.target.alive:
			h.order = "idle"
			h.target = null
		else:
			return   # a player's attack order
	if h.order != "idle":
		return
	var t = pick_target(h)
	if t != null:
		h.hk_pick = t
		h.cmd_attack(t)
		return
	h.hk_pick = null
	h.hk_prowl_t -= 0.25
	if h.hk_prowl_t <= 0.0:
		h.hk_prowl_t = PROWL_REPICK
		var spot = _prowl_spot(h)
		if spot != null:
			h.cmd_move(spot)


## The crystal field farthest from the hunter's own base (a stand-in for "where the enemy harvesters are").
static func _prowl_spot(h):
	var hq = G.nearest_building(h.team, "hq", h.position)
	if hq == null:
		return null
	var best = null
	var bd := -1.0
	for c in G.crystals:
		if not is_instance_valid(c) or c.get("is_wreck") == true:
			continue
		var d: float = c.position.distance_to(hq.position)
		if d > bd:
			bd = d
			best = c
	return best.position if best != null else null


## Player hotkey: next mission for the selected hunters. Returns the new mission name ("" when none selected).
static func cycle_mission(units: Array) -> String:
	var name := ""
	for u in units:
		if is_instance_valid(u) and u.kind == "hunter":
			if name == "":
				name = MISSIONS[(MISSIONS.find(u.hk_mission) + 1) % MISSIONS.size()]
			u.hk_mission = name
	return name


static func count(team: int) -> int:
	var n: int = G.queues[team]["factory"].count("hunter")
	for u in G.units:
		if u.team == team and u.alive and u.kind == "hunter":
			n += 1
	return n
