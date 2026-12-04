# Shardfall - GPL-3.0-or-later
extends RefCounted
## Day and night (Job change #81, step 1: sight only).
## One full cycle is CYCLE seconds of SIM time (G.time), so the same seed gives the same night in every run.
## Night cuts ground sight; sensors keep theirs, aerial scouts lose the most. Both teams get the same rules.
## Visuals (lights, sky) and weather come in later steps; this file only holds the numbers.

const CYCLE := 720.0          # one day in sim seconds (12 game-minutes)
## Job change #109: twilight is 144 s (was 72 s) and eased with smoothstep, so dark and light come slowly.
const DUSK_AT := 0.38         # fraction of the cycle where dusk starts
const NIGHT_AT := 0.58        # dusk ends, full night
const DAWN_AT := 0.80         # night ends, dawn starts (and lasts to the end of the cycle)
const NIGHT_SIGHT := {        # sight multiplier at full night, by unit kind (default: ground)
	"airscout": 0.5,
	"sensor": 1.0,
}
const GROUND_NIGHT_SIGHT := 0.6

static var _last_phase := ""


## Fraction of the day, 0..1 (0 = start of day).
static func fraction() -> float:
	return fposmod(G.time, CYCLE) / CYCLE


## 0 in daylight, 1 at full night, ramping through dusk and dawn.
static func night_amount() -> float:
	var f := fraction()
	if f < DUSK_AT:
		return 0.0
	if f < NIGHT_AT:
		return smoothstep(0.0, 1.0, (f - DUSK_AT) / (NIGHT_AT - DUSK_AT))
	if f < DAWN_AT:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (f - DAWN_AT) / (1.0 - DAWN_AT))


## "Day", "Dusk", "Night" or "Dawn".
static func phase_name() -> String:
	var f := fraction()
	if f < DUSK_AT:
		return "Day"
	if f < NIGHT_AT:
		return "Dusk"
	if f < DAWN_AT:
		return "Night"
	return "Dawn"


## Multiplier on a unit's sight radius right now. Exactly 1.0 when the feature is off or it is day.
static func sight_mult(kind: String) -> float:
	if not G.Features.on("daynight"):
		return 1.0
	var a := night_amount()
	if a <= 0.0:
		return 1.0
	var night: float = NIGHT_SIGHT.get(kind, GROUND_NIGHT_SIGHT)
	return lerpf(1.0, night, a)


## Called once per sim tick from g.gd: a short message when dusk or dawn starts.
static func tick(hud) -> void:
	if not G.Features.on("daynight"):
		return
	var p := phase_name()
	if p == _last_phase:
		return
	var first := _last_phase == ""
	_last_phase = p
	if first or hud == null:
		return
	if p == "Dusk":
		hud.alert("Dusk: ground sight is shorter for a while.", Color(1.0, 0.8, 0.5))
	elif p == "Dawn":
		hud.alert("Dawn: sight is back to normal.", Color(0.8, 0.9, 1.0))
