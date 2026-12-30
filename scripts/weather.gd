# Shardfall - GPL-3.0-or-later
extends RefCounted
## Weather (Job change #81, step 2: states and forecast).
## One state at a time: CLEAR, RAIN, HEAVY FOG, STORM. Each lasts 2-5 game minutes. The next state is
## rolled with the seeded game RNG and announced 20-40 s before it starts, so it is never a surprise.
## Both teams get the same multipliers. Sensors and spies are never changed (they are the counter to fog).
## Visuals, sound and mud come in later steps; this file only holds the rules and the numbers.

const CLEAR := 0
const RAIN := 1
const HEAVY_FOG := 2
const STORM := 3
const NAMES := ["Clear", "Rain", "Heavy fog", "Storm"]
const WEIGHTS := [40, 30, 20, 10]   # dice weights for the next state (never the same state twice in a row)
const FIRST_MIN := 180.0            # the first change is not before ~3 min
const STATE_MIN := 120.0
const STATE_MAX := 300.0
const LEAD_MIN := 20.0              # forecast lead time, seconds
const LEAD_MAX := 40.0
const GROUND_SIGHT := [1.0, 0.85, 0.4, 0.85]   # sight multiplier for ground units, by state
const AERIAL_SIGHT := [1.0, 0.85, 0.2, 0.85]   # air scouts and bombers
const UNCHANGED_KINDS := ["sensor", "spy"]     # fog counters: these keep their full sight
const AERIAL_KINDS := ["airscout", "bomber"]
const MESSAGES := [
	"The weather clears.",
	"Rain: sight is a little shorter and bombers are grounded.",
	"Heavy fog: ground sight falls to 40%, air scouts are nearly blind. Sensors still see.",
	"Storm: rain and gusts, bombers are grounded.",
]

static var state := CLEAR
static var next_state := CLEAR
static var change_at := INF       # sim time when the current state ends
static var lead := 30.0           # forecast lead for the next change
static var forecast_done := false
static var forecasts := 0         # how many forecasts fired (tests read this)
static var last_lead := 0.0       # change_at minus the time the last forecast fired
static var rng := RandomNumberGenerator.new()

## Step 5 (#81): mud. Rain and storm soak the ground, clear days dry it. One map-wide level (0..1) for now:
## roads get slower when it is high (see RoadBuild.speed_mult). Per-cell mud is a later refinement.
const MUD_RATE := [-1.0 / 120.0, 1.0 / 60.0, -1.0 / 180.0, 1.0 / 30.0]   # per second, indexed by weather state
const MUD_WARN := 0.6              # roads start to slow (and the player is told) at this level
static var mud := 0.0


## Seeded like Breakthrough: SHARDFALL_SEED gives a fixed sequence (offset so it differs from other rolls).
static func reset(seed: int = -1) -> void:
	state = CLEAR
	mud = 0.0
	forecast_done = false
	forecasts = 0
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED")) + 11
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	change_at = G.time + FIRST_MIN + rng.randf_range(0.0, 60.0)
	lead = rng.randf_range(LEAD_MIN, LEAD_MAX)
	next_state = _roll(state)


static func on() -> bool:
	return G.Features.on("weather")


## Dice roll for the next state, weighted, never the current state.
static func _roll(current: int) -> int:
	var fog: bool = G.Features.on("heavy_fog")
	var total := 0
	for i in WEIGHTS.size():
		if i != current and (fog or i != HEAVY_FOG):
			total += WEIGHTS[i]
	var r := rng.randi_range(1, total)
	var acc := 0
	for i in WEIGHTS.size():
		if i == current or (i == HEAVY_FOG and not fog):
			continue
		acc += WEIGHTS[i]
		if r <= acc:
			return i
	return CLEAR


## Called once per sim tick from g.gd. Uses sim time only, so a seed gives the same weather in every run.
static func tick(hud = null) -> void:
	if not on():
		return
	var t: float = G.time
	if not forecast_done and next_state == HEAVY_FOG and not G.Features.on("heavy_fog"):
		next_state = _roll(state)   # rolled before the switch was read, or by an older save
	if not forecast_done and t >= change_at - lead:
		forecast_done = true
		forecasts += 1
		last_lead = change_at - t
		if hud != null:
			hud.alert("Forecast: %s in %d s." % [NAMES[next_state].to_lower(), int(change_at - t)], Color(0.8, 0.9, 1.0))
	if t >= change_at:
		state = next_state
		G.Recap.note("weather", "both", NAMES[state].to_lower() + " weather")
		change_at = t + rng.randf_range(STATE_MIN, STATE_MAX)
		lead = rng.randf_range(LEAD_MIN, LEAD_MAX)
		next_state = _roll(state)
		forecast_done = false
		if hud != null:
			hud.alert(MESSAGES[state], Color(0.75, 0.85, 1.0))
		_play_cue(state)


## Step 4 (#81): a short sound cue when the weather turns. Visual/audio only, never read by the sim.
## Skipped when there is no sound system (headless runs).
static func _play_cue(s: int) -> void:
	if G.sfx == null:
		return
	if s == RAIN:
		G.sfx.play("rustle", null, -6.0)
	elif s == STORM:
		G.sfx.play("rustle", null, -2.0)
		G.sfx.play("boom", null, -14.0)


static func state_name() -> String:
	return NAMES[state]


## Multiplier on a unit's sight radius in the current weather. Exactly 1.0 when the feature is off.
static func sight_mult(kind: String) -> float:
	if not on() or UNCHANGED_KINDS.has(kind):
		return 1.0
	var table = AERIAL_SIGHT if AERIAL_KINDS.has(kind) else GROUND_SIGHT
	return float(table[state])


## Step 5 (#81): mud rises in rain and storm, falls otherwise. Called every sim tick from g.gd.
static func mud_tick(delta: float, hud = null) -> void:
	if not mud_on():
		mud = 0.0
		return
	var before := mud
	mud = clampf(mud + MUD_RATE[state] * delta, 0.0, 1.0)
	if hud != null and before < MUD_WARN and mud >= MUD_WARN:
		hud.alert("Roads are turning muddy.", Color(0.85, 0.75, 0.55))


static func mud_on() -> bool:
	return on() and G.Features.on("mud")


## Mud level as the rules see it (0 when the feature is off).
static func mud_now() -> float:
	return mud if mud_on() else 0.0


## Bombers cannot take off (their suicide run stops) in rain or storm.
static func bombers_grounded() -> bool:
	return on() and (state == RAIN or state == STORM)
