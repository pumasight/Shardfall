# Shardfall - GPL-3.0-or-later
extends RefCounted
## Surprise attacks, slice 1 (Job change #85 amendment, part A: the "neglected route").
## Now and then an AI wave ignores its nearest target and hits the player's LEAST WATCHED building,
## the one with the fewest defenders nearby. "Watched" is counted only from what the attacking side can
## see (fog rules), so the AI never cheats. Each side rolls with its own seeded RNG, at most once per
## COOLDOWN seconds, so it is rare and fair by design.
## Off in tests unless SHARDFALL_SURPRISE=1 (keeps the old self-tests unchanged).

const COOLDOWN := 300.0   # at most one surprise per side per five minutes
const CHANCE := 0.3       # chance per eligible wave launch
const WATCH_R := 30.0     # defenders this close to a building count as watching it

static var force_on := false       # tests only: allow surprises even in a test run
static var base_seed := -1         # -1 = random games; otherwise per-team seeds derive from it
static var _rng_by_team := {}      # team -> RandomNumberGenerator
static var _last_t := {}           # team -> time of the last surprise
static var count := {}             # team -> surprises launched this game

# Feint 1, decoy wave (#85 amendment B1): a couple of units show themselves on the obvious route
# while the main wave takes the least-watched route. Own cooldown and RNG stream, so it never
# changes the surprise rolls above.
const DECOY_CHANCE := 0.25
const DECOY_COOLDOWN := 240.0
const DECOY_UNITS := 2     # units in the decoy group (taken from the end of the wave)
const DECOY_MIN_GROUP := 4 # smaller waves never split

static var _decoy_rng_by_team := {}
static var _decoy_last_t := {}
static var decoys := {}    # team -> decoy feints launched this game


static func reset(seed: int = -1) -> void:
	base_seed = seed
	_rng_by_team.clear()
	_last_t.clear()
	count.clear()
	_decoy_rng_by_team.clear()
	_decoy_last_t.clear()
	decoys.clear()
	_probe_rng_by_team.clear()
	_probe_last_t.clear()
	probes.clear()
	_bait_rng_by_team.clear()
	_bait_last_t.clear()
	baits.clear()
	_buildup_rng_by_team.clear()
	_buildup_last_t.clear()
	buildups.clear()


## On in normal play; in test runs only when a test asks for it.
static func enabled() -> bool:
	if not G.Features.on("surprise"):
		return false
	if force_on:
		return true
	# Lab flag (#85 amendment): SHARDFALL_AIVAI_SURPRISE=1 turns surprises on in AI-vs-AI runs,
	# =0 forces them off. Unset = the default for test runs (off unless SHARDFALL_SURPRISE=1).
	var lab := OS.get_environment("SHARDFALL_AIVAI_SURPRISE")
	if lab == "0":
		return false
	if lab == "1":
		return true
	return OS.get_environment("SHARDFALL_TEST") == "" or OS.get_environment("SHARDFALL_SURPRISE") == "1"


static func _rng(team: int) -> RandomNumberGenerator:
	if not _rng_by_team.has(team):
		var r := RandomNumberGenerator.new()
		if base_seed >= 0:
			r.seed = base_seed + team * 1000
		else:
			r.randomize()
		_rng_by_team[team] = r
	return _rng_by_team[team]


## Called once per wave launch. Consumes the team's RNG only when the cooldown has passed,
## so the same seed and the same call times always give the same answers.
static func roll(team: int, t: float) -> bool:
	if not enabled():
		return false
	if t - _last_t.get(team, -INF) < COOLDOWN:
		return false
	if _rng(team).randf() >= CHANCE:
		return false
	_last_t[team] = t
	count[team] = count.get(team, 0) + 1
	return true


## How many defenders stand within WATCH_R of each candidate building.
static func watch_values(points: Array, defenders: Array) -> Array:
	var out: Array = []
	for p in points:
		var n := 0
		for d in defenders:
			if d.distance_to(p) <= WATCH_R:
				n += 1
		out.append(n)
	return out


## Index of the least-watched candidate (first one wins a tie); -1 when there are none.
static func pick_neglected(watch: Array) -> int:
	var best := -1
	for i in watch.size():
		if best < 0 or watch[i] < watch[best]:
			best = i
	return best


static func _decoy_rng(team: int) -> RandomNumberGenerator:
	if not _decoy_rng_by_team.has(team):
		var r := RandomNumberGenerator.new()
		if base_seed >= 0:
			r.seed = base_seed + team * 1000 + 500
		else:
			r.randomize()
		_decoy_rng_by_team[team] = r
	return _decoy_rng_by_team[team]


## Called once per wave launch (only when no surprise was rolled). Same seed, same answers.
static func roll_decoy(team: int, t: float) -> bool:
	if not enabled():
		return false
	if t - _decoy_last_t.get(team, -INF) < DECOY_COOLDOWN:
		return false
	if _decoy_rng(team).randf() >= DECOY_CHANCE:
		return false
	_decoy_last_t[team] = t
	decoys[team] = decoys.get(team, 0) + 1
	return true

# Feint 2, probe and withdraw (#85 amendment B2): a pair of units touches the defended point, then
# pulls back home after PROBE_TIME seconds, to draw defenders out of position. Own RNG stream and
# cooldown, so it never changes the rolls above.
const PROBE_CHANCE := 0.2
const PROBE_COOLDOWN := 200.0
const PROBE_UNITS := 2     # units in the probing pair (taken from the end of the wave)
const PROBE_MIN_GROUP := 6 # smaller waves never probe
const PROBE_TIME := 12.0   # seconds at the defended point before the pair withdraws

static var _probe_rng_by_team := {}
static var _probe_last_t := {}
static var probes := {}    # team -> probe feints launched this game


static func _probe_rng(team: int) -> RandomNumberGenerator:
	if not _probe_rng_by_team.has(team):
		var r := RandomNumberGenerator.new()
		if base_seed >= 0:
			r.seed = base_seed + team * 1000 + 700
		else:
			r.randomize()
		_probe_rng_by_team[team] = r
	return _probe_rng_by_team[team]


## Called once per wave launch (only when no surprise or decoy was rolled). Same seed, same answers.
static func roll_probe(team: int, t: float) -> bool:
	if not enabled():
		return false
	if t - _probe_last_t.get(team, -INF) < PROBE_COOLDOWN:
		return false
	if _probe_rng(team).randf() >= PROBE_CHANCE:
		return false
	_probe_last_t[team] = t
	probes[team] = probes.get(team, 0) + 1
	return true

# Feint 3, harvester bait (#85 amendment B3): the last unit of a big wave runs at the player's nearest
# harvester, alone, to pull defenders out of position, then pulls back home after BAIT_TIME. Own RNG
# stream and cooldown, so it never changes the rolls above.
const BAIT_CHANCE := 0.2
const BAIT_COOLDOWN := 240.0
const BAIT_MIN_GROUP := 5  # smaller waves never send a bait
const BAIT_TIME := 15.0    # seconds the bait stays at the lure before it withdraws

static var _bait_rng_by_team := {}
static var _bait_last_t := {}
static var baits := {}     # team -> bait feints launched this game


static func _bait_rng(team: int) -> RandomNumberGenerator:
	if not _bait_rng_by_team.has(team):
		var r := RandomNumberGenerator.new()
		if base_seed >= 0:
			r.seed = base_seed + team * 1000 + 900
		else:
			r.randomize()
		_bait_rng_by_team[team] = r
	return _bait_rng_by_team[team]


## Called once per wave launch (only when no other feint was rolled). Same seed, same answers.
static func roll_bait(team: int, t: float) -> bool:
	if not enabled():
		return false
	if t - _bait_last_t.get(team, -INF) < BAIT_COOLDOWN:
		return false
	if _bait_rng(team).randf() >= BAIT_CHANCE:
		return false
	_bait_last_t[team] = t
	baits[team] = baits.get(team, 0) + 1
	return true

# Feint 4, false build-up (#85 amendment B4): a big wave first gathers visibly near the obvious target
# for BUILDUP_TIME seconds, then leaves for the least-watched route. Own RNG stream and cooldown.
const BUILDUP_CHANCE := 0.2
const BUILDUP_COOLDOWN := 260.0
const BUILDUP_MIN_GROUP := 5  # smaller waves never mass up
const BUILDUP_TIME := 30.0    # seconds the wave gathers in plain view before it moves out

static var _buildup_rng_by_team := {}
static var _buildup_last_t := {}
static var buildups := {}     # team -> build-up feints launched this game


static func _buildup_rng(team: int) -> RandomNumberGenerator:
	if not _buildup_rng_by_team.has(team):
		var r := RandomNumberGenerator.new()
		if base_seed >= 0:
			r.seed = base_seed + team * 1000 + 1200
		else:
			r.randomize()
		_buildup_rng_by_team[team] = r
	return _buildup_rng_by_team[team]


## Called once per wave launch (only when no other feint was rolled). Same seed, same answers.
static func roll_buildup(team: int, t: float) -> bool:
	if not enabled():
		return false
	if t - _buildup_last_t.get(team, -INF) < BUILDUP_COOLDOWN:
		return false
	if _buildup_rng(team).randf() >= BUILDUP_CHANCE:
		return false
	_buildup_last_t[team] = t
	buildups[team] = buildups.get(team, 0) + 1
	return true
