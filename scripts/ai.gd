extends Node
## Enemy commander: mines, trains a mixed army, rebuilds its base, raids, and attacks in growing waves.

const Hills = preload("res://scripts/hills.gd")
const Surprise = preload("res://scripts/surprise.gd")

# This AI's team and the opponent's. Team-neutral: the same brain can command either side.
var T := G.ENEMY
var O := G.PLAYER


## Job change #65: the AI honours the truce rules itself (no attacks, no crossing into our half during a truce).
func _issue(team: int, cmd: Dictionary) -> void:
	if G.Truce.ai_allows(team, cmd):
		G.issue(team, cmd)


## Call before add_child() to command another team (used by the AI-vs-AI lab).
func setup(team: int) -> void:
	T = team
	O = 1 - team

# Job change #31 (step 1): intelligence 1-20 rolled per game. 0 = not rolled (legacy 1 s tick, normal play
# unchanged). Only the reaction speed is wired so far; the rest of the skill table comes next.
const INTEL_MIN := 1
const INTEL_MAX := 20
const THINK_SLOW := 3.0   # seconds between decisions at intel 1
const THINK_FAST := 0.5   # seconds between decisions at intel 20
var intel := 0

# Job change #31 step 2: the rest of the skill table, all in one place. intel 0 (not rolled) uses the
# legacy values, so normal play is unchanged. Gates are the minimum intel before the AI builds that unit.
const SKILL := {
	"gate_bomber": 5,       # suicide bombers
	"gate_sensor": 6,       # sensor drone (scouting)
	"gate_sniper": 9,       # snipers
	"gate_hunter": 8,       # hunter-killers (#19)
	"gate_mortar": 11,      # mortars (artillery)
	"hold_ratio_low": 4.0,  # low intel: holds back only when the player has 4x the fighters at the target
	"hold_ratio_high": 2.5, # high intel: holds back at 2.5x, the cautious read of a strong army
	"hold_ratio_legacy": 3.0,
	"slip_max_intel": 5,    # intel at or below this: sometimes wastes a production decision
	"slip_chance": 0.2,     # chance per decision of such a slip
}


# Job change #31 step 3: general types (original names and quotes). Each type scales the legacy
# numbers; "" = no general (legacy values, normal play unchanged). Flaws are real code paths:
#   attack_mult  scales the hold-back ratio (above 1 = waits for a bigger edge before attacking)
#   wait_mult    scales the time between waves (below 1 = attacks sooner)
#   group_mult   scales the minimum wave size (above 1 = waits for a bigger army)
#   hold_allowed false = never holds back (flaw: walks into the first big fort)
const GENERALS := {
	"cautious":     {"name": "General Harrow", "quote": "Hold until we are certain.", "attack_mult": 1.4, "wait_mult": 1.3, "group_mult": 1.0, "hold_allowed": true},
	"brash":        {"name": "General Vance", "quote": "Hit them now, think later.", "attack_mult": 0.7, "wait_mult": 0.6, "group_mult": 0.6, "hold_allowed": true},
	"suicidal":     {"name": "General Kade", "quote": "Forward. Never back.", "attack_mult": 1.0, "wait_mult": 0.7, "group_mult": 0.5, "hold_allowed": false},
	"methodical":   {"name": "General Ostrand", "quote": "Every piece in its place.", "attack_mult": 1.1, "wait_mult": 1.2, "group_mult": 1.3, "hold_allowed": true},
	"opportunist":  {"name": "General Fenn", "quote": "Wait for the mistake.", "attack_mult": 1.0, "wait_mult": 1.1, "group_mult": 1.0, "hold_allowed": true},
	"trickster":    {"name": "General Lisle", "quote": "Let them look the wrong way.", "attack_mult": 0.9, "wait_mult": 1.0, "group_mult": 0.9, "hold_allowed": true},
	"perfectionist": {"name": "General Mercer", "quote": "Not until it is perfect.", "attack_mult": 1.0, "wait_mult": 1.0, "group_mult": 1.8, "hold_allowed": true},
	"gambler":      {"name": "General Dace", "quote": "All of it on one roll.", "attack_mult": 1.2, "wait_mult": 0.8, "group_mult": 0.8, "hold_allowed": true},
	"turtle":       {"name": "General Oakes", "quote": "Walls first, always.", "attack_mult": 1.6, "wait_mult": 1.5, "group_mult": 1.2, "hold_allowed": true},
}
const NEUTRAL_GENERAL := {"name": "", "quote": "", "attack_mult": 1.0, "wait_mult": 1.0, "group_mult": 1.0, "hold_allowed": true}
var general := ""   # key into GENERALS; "" = no general (legacy)


## The general's numbers (neutral when none is set or the key is unknown).
func _gen() -> Dictionary:
	return GENERALS.get(general, NEUTRAL_GENERAL)


## Seconds until the next decision. Higher intelligence reacts faster.
func think_gap() -> float:
	if intel <= 0:
		return 1.0
	var f := float(clampi(intel, INTEL_MIN, INTEL_MAX) - INTEL_MIN) / float(INTEL_MAX - INTEL_MIN)
	return lerpf(THINK_SLOW, THINK_FAST, f)


## True if this intelligence may use a tactic with the given gate (intel 0 = legacy, always allowed).
func _can_tactic(gate: int) -> bool:
	return intel <= 0 or intel >= gate


## Fighters per attacker the AI needs before it holds back. Smarter AI is more cautious.
func _hold_ratio() -> float:
	var base: float = SKILL["hold_ratio_legacy"]
	if intel > 0:
		var f := float(clampi(intel, INTEL_MIN, INTEL_MAX) - INTEL_MIN) / float(INTEL_MAX - INTEL_MIN)
		base = lerpf(SKILL["hold_ratio_low"], SKILL["hold_ratio_high"], f)
	return base / float(_gen()["attack_mult"])   # above 1 = wants a bigger edge, so holds back sooner


## Hold back this wave? Pure rule (no state), so the general tests can check it directly.
## A general with hold_allowed false never holds; at most one hold in a row.
static func hold_decision(allowed: bool, defenders: int, group_size: int, ratio: float, holds_so_far: int) -> bool:
	return allowed and float(defenders) >= ratio * float(group_size) and holds_so_far < 1


## One d20 roll from the game's seeded RNG (Skirmish rolls at start; a fixed seed repeats the game).
## `difficulty` (Job change #62) limits the roll: Easy 1-8, Normal 5-16, Hard 13-20. Default -1 = the full range.
const DIFFICULTY_RANGE := [[1, 8], [5, 16], [13, 20]]


## Which units may join an attack wave at home: idle, near home, and healthy.
## Illness (#86 slice 7): sick troopers (sick_until > 0) stay home to recover.
static func wave_fit(order: String, sick_until: float, dist_home: float) -> bool:
	return order == "idle" and sick_until <= 0.0 and dist_home <= 55.0


static func roll_intel(rng: RandomNumberGenerator, difficulty: int = -1) -> int:
	if difficulty >= 0 and difficulty < DIFFICULTY_RANGE.size():
		var r: Array = DIFFICULTY_RANGE[difficulty]
		return rng.randi_range(r[0], r[1])
	return rng.randi_range(INTEL_MIN, INTEL_MAX)


## Picks a general key (the nine named generals, not the legacy neutral set) from the seeded RNG.
static func roll_general(rng: RandomNumberGenerator) -> String:
	var keys := GENERALS.keys()
	return keys[rng.randi() % keys.size()]


var t := 0.0
var think := 2.0
var _probes: Array = []   # probe-and-withdraw pairs (#85 B2): {units, back_t}
var income := 0.0
var wave_t := 120.0
var wave_n := 0
var wave_gap := 1.0   # mission difficulty scale on the gap between waves (#204b)
var harass_done := false
var holds := 0
# Lab only (SHARDFALL_AIVAI_FAIR_AI): spots where the AI last SAW a player building.
# With no cheat, this memory is the only way to find a target that is out of sight.
var _mem: Array = []
# Lab only (SHARDFALL_AIVAI_BASE_MEM=1, with FAIR_AI): the AI knows where the enemy
# start base is (map knowledge, like a human who scouted the map). Without it, fair
# AIs never find a first target and stall with a full bank (session 89).
var BASE_MEM := OS.get_environment("SHARDFALL_AIVAI_BASE_MEM") != "0"   # #205: on by default (the start spot is map knowledge)
var _base_known := false
var _start_spots: Array = []   # where the other side STARTED: map knowledge, the AI may always search there
# Lab only (SHARDFALL_AIVAI_SPEND=1): lifts the army cap and raises the harvester gate
# in _produce so the bank can be spent. Off in normal play (session 90).
var SPEND := OS.get_environment("SHARDFALL_AIVAI_SPEND") == "1"
var harv_alive := 1
var layout: Array = []
var defend_cd := 0.0


func _ready() -> void:
	for b in G.buildings:
		if b.team == T and b.kind != "hq" and b.kind != "bridge":
			layout.append([b.kind, b.cell0])
	# #186: a campaign mission may script more buildings for the AI to put up over time: [kind, cell, at_seconds].
	var lv: Dictionary = G.world.level if G.world != null and "level" in G.world else {}
	if T == G.ENEMY:
		for p in lv.get("enemy_plan", []):
			layout.append([p[0], Vector2i(p[1][0], p[1][1]), float(p[2])])
		# #204b: mission difficulty paces the waves (1.0 on Normal, so Normal is unchanged).
		var pace: Dictionary = lv.get("enemy_pace", {})
		wave_t *= float(pace.get("first", 1.0))
		wave_gap = float(pace.get("wait", 1.0))


func _physics_process(delta: float) -> void:
	if G.paused:
		return
	delta *= G.sim_speed
	if G.game_over:
		return
	t += delta
	# #205: no AI-only income any more. The AI earns what its harvesters bring plus the small trickle both teams get (g.gd).
	defend_cd -= delta
	think -= delta
	if think > 0.0:
		return
	think = think_gap()
	if G.count_buildings(T, "hq", false) > 0:
		_rebuild()
	_produce()
	_plant_ieds()
	_bunker()
	_roads()
	_attack()
	_spy()


## Change #49 step 3: after 8 minutes the AI lays a few roads from its HQ to its nearest far crystal field,
## one job at a time (same RoadBuild rules and prices as the player).
var roads_built := 0
const MAX_AI_ROADS := 3

func _roads() -> void:
	if t < 480.0 or roads_built >= MAX_AI_ROADS or not G.Features.on("roads") or G.money[T] < 300:
		return
	for j in G.road_jobs:
		if j["team"] == T:
			return
	var hq = G.nearest_building(T, "hq", Vector3.ZERO)
	if hq == null:
		return
	var best = null
	var bd := 1e9
	for c in G.crystals:
		if not is_instance_valid(c):
			continue
		var d: float = c.position.distance_to(hq.position)
		if d > 30.0 and d < bd and not G.RoadBuild.on_road(c.position):
			bd = d
			best = c
	if best == null:
		return
	var r: Dictionary = G.RoadBuild.order(T, hq.position + (best.position - hq.position).normalized() * 9.0, best.position)
	roads_built += 1   # count refusals too, so it never loops on an impossible route
	if r["ok"]:
		print("[ai] road ordered cells=%d" % r["cells"])
	else:
		print("[ai] road refused: %s" % r["reason"])


## Change #55 step 3: one bunker per phase on the enemy's route to the player's base. The slot rules
## (G.bunker_free / G.can_build) decide whether it may build; this only picks a free spot near the route.
func _bunker() -> void:
	if not G.Features.on("bunkers") or not G.can_build(T, "bunker"):
		return
	var cost: int = G.BUILDINGS["bunker"]["cost"]
	if G.money[T] < cost + 150 or t < _build_busy_until:
		return
	var mine = G.nearest_building(T, "hq", Vector3.ZERO)
	var theirs = G.nearest_building(O, "hq", Vector3.ZERO)
	if mine == null or theirs == null:
		return
	var base: Vector2i = G.cell_of(mine.position.lerp(theirs.position, 0.4))
	var size: Vector2i = G.BUILDINGS["bunker"]["size"]
	# Spiral outward from the route point; the first free 2x2 spot wins.
	for r in range(0, 13, 2):
		for dx in range(-r, r + 1, 2):
			for dz in [-r, r]:
				if _try_bunker(base + Vector2i(dx, dz), size, cost):
					return
		for dz in range(-r + 2, r - 1, 2):
			for dx in [-r, r]:
				if _try_bunker(base + Vector2i(dx, dz), size, cost):
					return


func _try_bunker(c0: Vector2i, size: Vector2i, cost: int) -> bool:
	if not G.area_free(c0, size):
		return false
	# #186: never beside a bridge: a bunker in range shoots the crossing down in seconds and cuts the map in two.
	for br in G.bridges:
		if br.alive and br.position.distance_to(G.cell_center(c0)) < 30.0:
			return false
	G.money[T] -= cost
	G.world.spawn_building("bunker", T, c0, false)
	_build_busy_until = t + float(G.BUILDINGS["bunker"]["time"])
	return true


## Change #56 step 2: in the endgame the AI queues its one spy (G.spy_used keeps it to one) and sends it
## to the player's Command Center. The spy dies on arrival and that is not a loss. The AI does not use a
## snapshot: it already plans from building positions, so this step only proves the rule works for the AI.
## TODO: the AI does not hunt a player spy yet.
func _spy() -> void:
	var sp = null
	for u in G.units:
		if u.team == T and u.kind == "spy" and u.alive:
			sp = u
	if sp == null:
		if G.bunker_phase() == G.Bunkers.PHASES - 1 and G.grng.randf() < 0.05 and G.can_train(T, "spy"):
			G.queue_unit(T, "spy")
		return
	if G.Spies.arrived(sp, O):
		sp.die()
		G.lost[T] -= 1  # a spy spent on purpose is not a loss
		return
	if sp.order == "idle":
		var hq = G.nearest_building(O, "hq", sp.position)
		if hq != null:
			_issue(T, {"type": "move", "units": [sp], "pos": hq.position})


## Change #43: after 5 minutes the enemy plants a few hidden IEDs on the route between the two bases.
func _plant_ieds() -> void:
	if not G.Features.on("ieds") or t < 300.0 or G.grng.randf() > 0.5 or G.active_ieds(T) >= 3:
		return
	var mine = G.nearest_building(T, "hq", Vector3.ZERO)
	var theirs = G.nearest_building(O, "hq", Vector3.ZERO)
	if mine == null or theirs == null:
		return
	var p: Vector3 = mine.position.lerp(theirs.position, G.grng.randf_range(0.25, 0.4))
	G.place_ied(T, p + Vector3(G.grng.randf_range(-4.0, 4.0), 0.0, G.grng.randf_range(-4.0, 4.0)))


func _army() -> Array:
	var out: Array = []
	for u in G.units:
		if u.team == T and u.kind != "harvester" and u.kind != "hunter" and not u.garrison:
			out.append(u)
	return out


func _produce() -> void:
	# Low-intel slip: a human-like wasted decision (never a resource or vision cheat).
	if intel > 0 and intel <= SKILL["slip_max_intel"] and G.grng.randf() < SKILL["slip_chance"]:
		return
	var harvs := 0
	for u in G.units:
		if u.team == T and u.kind == "harvester":
			harvs += 1
	harv_alive = harvs
	harvs += G.queues[T]["factory"].count("harvester")
	var harv_goal := 2 if t > 300.0 else 1
	if SPEND:
		harv_goal = 4 if t > 300.0 else 2
	if harvs < harv_goal and G.can_train(T, "harvester"):
		if G.money[T] >= 900:
			G.queue_unit(T, "harvester")
		return
	var army: int = _army().size() + G.queues[T]["barracks"].size() + G.queues[T]["factory"].size()
	if not SPEND and army >= mini(10 + wave_n * 4, 45):
		return
	if G.queues[T]["barracks"].size() < 2 and G.can_train(T, "trooper"):
		G.queue_unit(T, "rocket" if G.grng.randf() < 0.35 else "trooper")
	if G.queues[T]["factory"].size() < 2 and G.can_train(T, "tank") and G.Company.want_vehicle(T):
		G.queue_unit(T, "tank" if G.grng.randf() < 0.55 else "buggy")
	# Scouting: keep one Sensor Drone alive after the opening (#13). Rare and
	# capped at one, so it does not crowd out the army. Same rules as the player.
	if t > 240.0 and G.grng.randf() < 0.02 and G.queues[T]["factory"].count("sensor") == 0 \
			and _sensors_alive() == 0 and _can_tactic(SKILL["gate_sensor"]) and G.can_train(T, "sensor"):
		G.queue_unit(T, "sensor")


	# Change #27: one medic for a decent infantry force, rare and capped at 2 (same rule for any team).
	if t > 200.0 and G.grng.randf() < 0.02 and G.queues[T]["barracks"].count("medic") == 0 \
			and _count_kind("medic") < 2 and _count_kind("trooper") + _count_kind("rocket") >= 6 and G.can_train(T, "medic"):
		G.queue_unit(T, "medic")

	# Change #42: suicide bombers in small numbers after a few minutes (the cap is in G.can_train).
	if t > 240.0 and G.grng.randf() < 0.02 and G.queues[T]["barracks"].count("bomber") == 0 \
			and _count_kind("bomber") < 1 + wave_n / 2 and _can_tactic(SKILL["gate_bomber"]) and G.can_train(T, "bomber"):
		G.queue_unit(T, "bomber")
	# Change #44: a couple of snipers after 5 minutes (they fire only at what the AI's own units can see).
	if t > 300.0 and G.grng.randf() < 0.02 and G.queues[T]["barracks"].count("sniper") == 0 \
			and _count_kind("sniper") < 1 + wave_n / 3 and _count_kind("sniper") < 2 and _can_tactic(SKILL["gate_sniper"]) and G.can_train(T, "sniper"):
		G.queue_unit(T, "sniper")
	# Change #19: one or two hunter-killers in the later game; same rules and the same vision as the player's.
	if t > 360.0 and G.grng.randf() < 0.02 and G.queues[T]["factory"].count("hunter") == 0 \
			and _count_kind("hunter") < 1 + wave_n / 4 and _count_kind("hunter") < 2 and _can_tactic(SKILL["gate_hunter"]) and G.can_train(T, "hunter"):
		G.queue_unit(T, "hunter")
	# Change #15: a few mortars late in the game; they only fire at what the AI's own units can see.
	if t > 420.0 and G.grng.randf() < 0.03 and G.queues[T]["factory"].count("mortar") == 0 \
			and _count_kind("mortar") < 1 + wave_n / 3 and _count_kind("mortar") < 3 and _can_tactic(SKILL["gate_mortar"]) and G.can_train(T, "mortar"):
		G.queue_unit(T, "mortar")
	# Change #52: use a breakthrough unit while the window is open (a few at a time).
	var bk: String = G.Breakthrough.active_kind(T)
	if bk != "" and _count_kind(bk) + G.queues[T][G.UNITS[bk]["from"]].count(bk) < 3 and G.can_train(T, bk):
		G.queue_unit(T, bk)


func _count_kind(k: String) -> int:
	var n := 0
	for u in G.units:
		if u.team == T and u.alive and u.kind == k:
			n += 1
	return n


func _sensors_alive() -> int:
	var n := 0
	for u in G.units:
		if u.team == T and u.kind == "sensor":
			n += 1
	return n


## #205: the AI builds one building at a time and waits that building's build time before the next (the player's
## construction takes time too), so a rebuilt base or a row of bunkers does not appear faster than a player could do it.
var _build_busy_until := 0.0

func _rebuild() -> void:
	if t < _build_busy_until:
		return
	for entry in layout:
		var kind: String = entry[0]
		var c0: Vector2i = entry[1]
		var exists := false
		for b in G.buildings:
			if b.team == T and b.kind == kind and b.cell0 == c0:
				exists = true
				break
		if exists:
			continue
		if entry.size() > 2 and t < float(entry[2]):
			continue   # scripted build-up: not yet
		var cost: int = G.BUILDINGS[kind]["cost"]
		if G.money[T] < cost or not G.can_build(T, kind):
			continue
		if not G.area_free(c0, G.BUILDINGS[kind]["size"]):
			continue
		G.money[T] -= cost
		G.world.spawn_building(kind, T, c0, false)
		_build_busy_until = t + float(G.BUILDINGS[kind]["time"])
		return


## Spots of the player's buildings this AI can see, or of the units if it sees no building. Costly (a scan of
## both armies): when asking for many units in one go, call it once and pass the result to _player_target.
func _seen_targets() -> Array:
	var out: Array = []
	for b in G.buildings:
		if b.team == O and (not G.FAIR_AI or G.side_sees(T, b.position, b.radius)):
			out.append(b.position)
	if out.is_empty():
		for u in G.units:
			if u.team == O and (not G.FAIR_AI or G.side_sees(T, u.position, u.radius)):
				out.append(u.position)
	return out


func _player_target(from: Vector3, seen = null):
	var best = null
	var bd := INF
	for p in (_seen_targets() if seen == null else seen):
		var d := from.distance_squared_to(p)
		if d < bd:
			bd = d
			best = p
	if best == null and G.FAIR_AI and not _mem.is_empty():
		# Nothing in sight: search the nearest remembered spot. It is used once; if the
		# player's buildings are still there, the AI sees them on arrival and re-remembers.
		var k := 0
		for i in range(1, _mem.size()):
			if from.distance_squared_to(_mem[i]) < from.distance_squared_to(_mem[k]):
				k = i
		best = _mem[k]
		_mem.remove_at(k)
	if best == null and G.FAIR_AI and not _start_spots.is_empty():
		best = _start_spots[0]   # nothing seen and nothing remembered: search where they started
		for sp in _start_spots:
			if from.distance_squared_to(sp) < from.distance_squared_to(best):
				best = sp
	return best


# Lab only: remember the player's buildings this team can currently see.
func _remember_player_sightings() -> void:
	for b in G.buildings:
		if b.team == O and G.side_sees(T, b.position, b.radius):
			var known := false
			for p in _mem:
				if p.distance_squared_to(b.position) < 64.0:   # within 8 m: same spot
					known = true
					break
			if not known:
				_mem.append(b.position)


## Tim 2026-12-26 (UNIFIED-RULES step 2): the enemy plays by the same rules, so its orders go to whole squads.
## Off = the old way: single men, each taken out of his squad.
func by_squads() -> bool:
	return G.Features.on("enemy_squads")


## Splits men into parties that get one order each. By squads: a squad comes when more than half its men are in the
## list, and then all of them come except the sick; men without a squad go one by one.
func _parties(men: Array) -> Array:
	if not by_squads():
		return men.map(func(u): return [u])
	var out: Array = []
	var seen := {}
	for u in men:
		if u.squad == null:
			out.append([u])
		elif not seen.has(u.squad):
			seen[u.squad] = true
			var all: Array = u.squad.living()
			if men.filter(func(m): return m.squad == u.squad).size() * 2 > all.size():
				out.append(all.filter(func(m): return m.sick_until <= 0.0))
	return out.filter(func(p): return not p.is_empty())


## The part of a wave that gets another task: by squads the smallest squad (nobody if that is the whole wave, or
## more than half of it), else the last `n` men.
func _detachment(group: Array, n: int) -> Array:
	if not by_squads():
		return group.slice(maxi(0, group.size() - n))
	var best: Array = []
	for party in _parties(group):
		if best.is_empty() or party.size() < best.size():
			best = party
	return best if best.size() * 2 <= group.size() else []


func _without(group: Array, part: Array) -> Array:
	return group.filter(func(u): return not part.has(u))


## One order for one party. A squad stays a squad and drops what it was doing.
func _send(party: Array, pos: Vector3, type := "amove") -> void:
	var sq = party[0].squad if by_squads() else null
	if sq == null:
		_issue(T, {"type": type, "units": party, "pos": pos})
		return
	_free_squad(sq)
	_issue(T, {"type": type, "units": party, "pos": pos, "from_squad": true})


func _free_squad(sq) -> void:
	if sq.role != "none":
		sq.set_role("none")
	sq._drop_objective()
	sq.defend_b = null
	sq.holding = false


func _hill_squad() -> bool:
	return G.squads[T].any(func(q): return q.role == "highground" and not q.living().is_empty())


## With three squads at home, the smallest goes up the best hill over the base (hill_garrison.gd used single men).
func _hold_hill(at_home: Array) -> void:
	if not G.Features.on("hill_garrison") or _hill_squad():
		return
	var hills: Array = G.HillGarrison.ranked(T)
	var parties := _parties(at_home).filter(func(p): return p[0].squad != null and G.squad_class(p[0]) != "support")
	if hills.is_empty() or parties.size() < 3:
		return
	parties.sort_custom(func(x, y): return x.size() < y.size())
	parties[0][0].squad.set_role("highground", G.cell_center(G.hills[hills[0][1]]["hill"]))


func _attack() -> void:
	if G.Truce.active:
		G.Truce.ai_roll()   # waves wait during a truce; the AI may betray it
		return
	if G.FAIR_AI:
		_remember_player_sightings()
		if BASE_MEM and not _base_known:
			# First call is at the start of the game: the enemy start buildings are the base.
			_base_known = true
			for b in G.buildings:
				if b.team == O:
					_mem.append(b.position)
					_start_spots.append(b.position)
	# Team-neutral home: our own HQ. (It used to be the building nearest the top-right corner, which is
	# our base only for team B; for team A it picked an arbitrary building and mis-sent idle units.)
	var hq = G.nearest_building(T, "hq", Vector3.ZERO)
	if hq == null:
		hq = G.nearest_building(T, "", Vector3.ZERO)
	var home: Vector3 = hq.position if hq != null else Vector3(G.MAP * 0.8, 0.0, G.MAP * 0.2)
	var army := _army()
	# Probe withdrawal (#85 B2): a probing pair pulls back home once its time at the target is up.
	# Note: during a truce this waits (the early return above), which is fine for now.
	for p in _probes.duplicate():
		if G.time >= p.back_t:
			_probes.erase(p)
			var alive: Array = p.units.filter(func(u): return is_instance_valid(u) and u.alive)
			if not alive.is_empty():
				for party in _parties(alive):
					_send(party, home, "move")
			print("[ai-feint] team=%d kind=%s_back" % [T, p.get("kind", "probe")])
	if by_squads():
		_hold_hill(army.filter(func(u): return u.order == "idle" and u.position.distance_to(home) <= 55.0))
		army = army.filter(func(u): return u.squad == null or u.squad.role != "highground")   # they stay up there
	# Units that pushed into the player's side keep going to the next target.
	var seen = null   # worked out once for all of them: it was redone per unit and froze big battles
	for party in _parties(army.filter(func(u): return u.order == "idle" and u.position.distance_to(home) > 55.0)):
		if seen == null:
			seen = _seen_targets()
		if G.Supply.on():   # the same rule as the player's officers: low in a lull = home to refill
			var s: float = G.Supply.of_men(party)
			if s >= 0.0 and s < G.Supply.LOW:
				_send(party, home, "move")
				continue
		var tgt = _player_target(party[0].position, seen)
		if tgt != null:
			_send(party, tgt)
	# An early raid on the player's harvester.
	if t > 70.0 and not harass_done:
		var bugs := army.filter(func(u): return u.kind == "buggy" and u.order == "idle")
		if by_squads():   # a squad with two buggies in it raids as a whole
			for party in _parties(army.filter(func(u): return u.order == "idle")):
				if party.filter(func(u): return u.kind == "buggy").size() >= 2:
					bugs = party
					break
				bugs = []
		if bugs.size() >= 2:
			harass_done = true
			var h = G.nearest_unit_of(O, "harvester", home)
			var dest = h.position if h != null else _player_target(home)
			if dest != null:
				if by_squads():
					_send(bugs, dest)
				else:
					for u in bugs.slice(0, 2):
						_send([u], dest)
	wave_t -= 1.0
	if wave_t > 0.0:
		return
	var idle := army.filter(func(u): return wave_fit(u.order, u.sick_until, u.position.distance_to(home)))
	idle.sort_custom(func(a, b): return a.position.distance_to(home) < b.position.distance_to(home))
	# Waves cap at 6 units; after 8 min (a long stalemate) the cap rises to 9 so late waves can break a turret line.
	var wave_cap := 6 if G.time < 480.0 else 9
	var wanted := maxi(1, roundi(mini(3 + wave_n * 2, wave_cap) * float(_gen()["group_mult"])))
	var group: Array
	if by_squads():
		group = []
		for party in _parties(idle):
			group.append_array(party)
		var guard := _detachment(group, 2)
		if not _hill_squad() and group.size() - guard.size() >= wanted:   # a squad stays home when the wave can miss it
			group = _without(group, guard)
	else:
		group = idle.slice(2 if idle.size() > 5 else 0)
	if group.size() < wanted:
		wave_t = 10.0
		return
	var dest = _player_target(home)
	if dest == null:
		return
	if _try_level(group):
		return
	# Hold back: if the player has at least three times as many fighters near the target, wait and build up.
	# At most 1 hold in a row, so the AI always attacks eventually.
	var defenders := 0
	for u in G.units:
		if u.team == O and u.alive and u.kind != "harvester" and u.position.distance_to(dest) < 30.0 and (not G.FAIR_AI or G.side_sees(T, u.position, u.radius)):
			defenders += 1
	if hold_decision(_gen()["hold_allowed"], defenders, group.size(), _hold_ratio(), holds):
		holds += 1
		wave_t = 20.0
		if G.hud != null:
			G.hud.alert("Enemy holds back: your army is too strong for wave %d." % (wave_n + 1), Color(0.7, 0.8, 1.0))
		print("[ai-hold] team=%d wave=%d group=%d defenders=%d hold=%d" % [T, wave_n + 1, group.size(), defenders, holds])
		return
	holds = 0
	# Surprise (#85 amendment A): now and then the wave skips the nearest target and hits the least-watched building.
	var sneaky = _neglected_target() if Surprise.roll(T, G.time) else null
	if sneaky != null:
		dest = sneaky
		print("[ai-surprise] team=%d wave=%d" % [T, wave_n + 1])
	# Feint (#85 amendment B1): the last few units of a big wave hit the obvious target,
	# the rest take the least-watched route. The alert still points at the obvious target.
	var real_dest = null
	if sneaky == null and group.size() >= Surprise.DECOY_MIN_GROUP and Surprise.roll_decoy(T, G.time):
		real_dest = _neglected_target()
		if real_dest != null:
			print("[ai-feint] team=%d wave=%d kind=decoy" % [T, wave_n + 1])
	# Feint (#85 amendment B2): a pair touches the obvious target, then withdraws (see the top of _attack).
	# Only when no other feint is running, so the two never fight over the same units.
	if sneaky == null and real_dest == null and group.size() >= Surprise.PROBE_MIN_GROUP and Surprise.roll_probe(T, G.time):
		var probe := _detachment(group, Surprise.PROBE_UNITS)
		if not probe.is_empty():
			group = _without(group, probe)
			_send(probe, dest)
			_probes.append({"units": probe, "back_t": G.time + Surprise.PROBE_TIME})
			print("[ai-feint] team=%d wave=%d kind=probe" % [T, wave_n + 1])
	# Feint (#85 amendment B3): the last unit of a big wave runs alone at the player's nearest harvester,
	# to pull defenders out of position, then withdraws. Skipped while a probe is out, so feints never share units.
	if sneaky == null and real_dest == null and _probes.is_empty() and group.size() >= Surprise.BAIT_MIN_GROUP and Surprise.roll_bait(T, G.time):
		var lure = G.nearest_unit_of(O, "harvester", home)
		var bait: Array = _detachment(group, 1) if lure != null else []
		if not bait.is_empty():
			group = _without(group, bait)
			_send(bait, lure.position)
			_probes.append({"units": bait, "back_t": G.time + Surprise.BAIT_TIME, "kind": "bait"})
			print("[ai-feint] team=%d wave=%d kind=bait" % [T, wave_n + 1])
	var decoy: Array = _detachment(group, Surprise.DECOY_UNITS) if real_dest != null else []
	wave_n += 1
	print("[ai-wave] team=%d n=%d t=%.0f group=%d general=%s" % [T, wave_n, G.time, group.size(), general])
	wave_t = maxf(55.0, 100.0 - wave_n * 6.0) * float(_gen()["wait_mult"]) * wave_gap
	# From wave 2 on, a few units hunt the player's nearest harvester first, then join the main push.
	# Sensors are hunted before harvesters: they expose the whole army (#13 cat and mouse).
	var hv = null
	if wave_n >= 2:
		hv = G.nearest_unit_of(O, "sensor", home)
		if hv == null:
			hv = G.nearest_unit_of(O, "harvester", home)
	var hunters: Array = []
	if hv != null:
		var hunt := 2 + (1 if wave_n >= 4 else 0)
		hunters = _detachment(_without(group, decoy), hunt) if by_squads() else group.slice(0, hunt)
	for party in _parties(group):
		if hunters.has(party[0]):
			_send(party, hv.position)
		else:
			# Decoy units stay on the obvious route; the main group uses real_dest when a feint is on.
			var goal: Vector3 = dest if (real_dest == null or decoy.has(party[0])) else real_dest
			_send(party, goal + Vector3(G.grng.randf_range(-5.0, 5.0), 0.0, G.grng.randf_range(-5.0, 5.0)))
	if G.hud != null:
		G.hud.alert("Enemy attack wave %d incoming from the %s!" % [wave_n, _compass(home - dest)], Color(1.0, 0.45, 0.35))
		G.sfx.play("warn", null, -6.0)
		G.hud.ping_minimap(home)
	for sq in G.squads[O]:
		if sq.patrol_toward(home - dest, _compass(home - dest)) and G.hud != null:
			G.hud.message("%s: patrol moving out to meet them to the %s." % [sq.officer if sq.officer != "" else sq.name, sq.patrol_side], Color(0.6, 0.9, 1.0))


## Change #23: after a few waves (and enough intelligence), a group with at least three siege units shells the
## enemy's plateau ridge instead of going through the front door. Returns true when it sent them.
func _try_level(group: Array) -> bool:
	if wave_n < 3 or not _can_tactic(12) or not G.Features.on("levelling") or G.grng.randf() > 0.3:
		return false
	var siege: Array = group.filter(func(u): return G.UNITS[u.kind].get("siege", false))
	if siege.size() < 3:
		return false
	var best = null
	var bd := INF
	for p in G.hills:
		if not G.Levelling.allowed(p) or G.Levelling.stage(p) >= 3 or G.Levelling.owner_of(p) != O:
			continue
		var d: float = G.cell_center(p["hill"]).distance_to(siege[0].position)
		if d < bd:
			bd = d
			best = p
	if best == null:
		return false
	_issue(T, {"type": "level", "units": siege, "plan": best, "from_squad": by_squads()})
	wave_t = 60.0
	print("[ai-level] team=%d siege=%d at %s" % [T, siege.size(), str(best["hill"])])
	return true


## Surprise (#85 amendment A): the player's building with the fewest defenders in sight of this AI.
func _neglected_target():
	var pts: Array = []
	for b in G.buildings:
		if b.team == O and (not G.FAIR_AI or G.side_sees(T, b.position, b.radius)):
			pts.append(b.position)
	if pts.size() < 2:
		return null
	var defs: Array = []
	for u in G.units:
		if u.team == O and u.alive and u.kind != "harvester" and (not G.FAIR_AI or G.side_sees(T, u.position, u.radius)):
			defs.append(u.position)
	var k := Surprise.pick_neglected(Surprise.watch_values(pts, defs))
	return pts[k] if k >= 0 else null


## Plain-English 8-point direction of a vector on the ground (x = east, z = south).
func _compass(v: Vector3) -> String:
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	var i := int(roundf(atan2(v.z, v.x) / (PI / 4.0))) % 8
	if i < 0:
		i += 8
	return names[i]


func on_attacked(victim, attacker) -> void:
	if defend_cd > 0.0 or not is_instance_valid(attacker):
		return
	if not victim.is_building and victim.kind != "harvester":
		return
	defend_cd = 4.0
	var p: Vector3 = attacker.position
	# Change #57 step 3: a field with a plateau is defended from the high ground (the ramp is the way up).
	var dest: Vector3 = Hills.top_for_field(G.hills, victim.position)
	if dest == Vector3.INF:
		dest = p
	var defenders: Array = []
	for party in _parties(_army().filter(func(u): return u.order == "idle" and u.position.distance_to(p) < 45.0)):
		defenders.append_array(party)
		if by_squads() and party[0].squad != null:
			_free_squad(party[0].squad)
	if G.Features.on("ai_orders") and not G.Truce.rules_on():
		# #187b: the same orders list the player uses: go there fighting, then hold the spot until it is clear.
		if not defenders.is_empty():
			_issue(T, {"type": "orders", "units": defenders, "mode": "set", "from_squad": by_squads(),
				"entries": [G.OrdersList.entry("amove", dest), G.OrdersList.entry("defend", dest, {"end": "clear", "r": 10.0})]})
		return
	for party in _parties(defenders):
		_send(party, dest)
