# Shardfall - GPL-3.0-or-later
extends RefCounted
## Night phantom sounds (Job change #81 step 6, minimal slice).
## At night a unit may "hear something" and freeze for 3-6 s, then carry on with its order.
## It never damages anything and never reveals anything.
## Simplifications (for now): one dice roll every 40-90 s for the whole map (not per unit or per squad),
## no sound cue, no squad leader requests, no digest line.
## Daylight: never. Heavy fog and storm: weaker. Units in a real fight (attack or react) are never picked.
## Seeded from SHARDFALL_SEED (+23) so the same seed gives the same phantoms.

const GAP_MIN := 40.0               # seconds between rolls
const GAP_MAX := 90.0
const STOP_MIN := 3.0               # how long the unit freezes
const STOP_MAX := 6.0
const NIGHT_CHANCE := 0.3           # chance per roll at full night in clear weather
const STATE_MULT := [1.0, 0.8, 0.5, 0.5]   # weather state: clear, rain, heavy fog, storm
const SKIP_KINDS := ["sensor", "airscout", "bomber", "spy"]   # scouts and spies are not "on the ground"
const FIGHTING := ["attack", "react"]        # a real fight always wins over a false alarm

static var rng := RandomNumberGenerator.new()
static var next_t := 0.0
static var count := 0               # phantoms so far this game (tests read this)


static func reset(seed: int = -1) -> void:
	count = 0
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED")) + 23
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	next_t = rng.randf_range(GAP_MIN, GAP_MAX)


## Normal games and the phantom test. Regular test runs stay exactly as before (the feature is skipped there).
static func on() -> bool:
	if not G.Features.on("phantom"):
		return false
	var env := OS.get_environment("SHARDFALL_TEST")
	return env == "" or env == "phantom" or OS.get_environment("SHARDFALL_PHANTOM") == "1"


static func tick(delta: float, hud = null) -> void:
	if not on():
		return
	next_t -= delta
	if next_t > 0.0:
		return
	next_t = rng.randf_range(GAP_MIN, GAP_MAX)
	var u = roll_now()
	if u != null and u.team == G.PLAYER and hud != null:
		hud.message("Night: a unit heard something in the dark.", Color(0.7, 0.75, 0.9))


## One roll. Returns the unit that froze, or null. The dice are always drawn in the same order,
## so a seed gives the same sequence in day and night.
static func roll_now():
	if not on():
		return null
	var roll := rng.randf()
	var chance: float = NIGHT_CHANCE * G.Daynight.night_amount() * STATE_MULT[G.Weather.state]
	if not G.Features.on("daynight"):
		chance = 0.0   # no night, nothing to hear in the dark
	var eligible := []
	for u in G.units:
		if _eligible(u):
			eligible.append(u)
	var idx := rng.randi_range(0, maxi(eligible.size() - 1, 0))
	if eligible.is_empty() or roll >= chance:
		return null
	var u = eligible[idx]
	u.phantom_stop = rng.randf_range(STOP_MIN, STOP_MAX)
	count += 1
	return u


static func _eligible(u) -> bool:
	if u == null or not u.alive or u.riding != null or u.garrison:
		return false
	if u.team != G.PLAYER and u.team != G.ENEMY:
		return false
	if SKIP_KINDS.has(u.kind) or FIGHTING.has(u.order):
		return false
	return true
