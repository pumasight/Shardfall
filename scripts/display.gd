# Shardfall - GPL-3.0-or-later
# Job change #140: brightness and contrast for the 3D view only (Environment adjustment), so cards and text stay
# unchanged. Saved in features.json. Display only: never read by the simulation or the replay.
extends RefCounted

const MIN_B := 0.5
const MAX_B := 1.3
const MIN_C := 0.8
const MAX_C := 1.3
const STEP := 0.05
## The new look (sand + photo sky) is much brighter than the classic one, so it starts dimmer at "100%".
const NEW_LOOK_BASE_B := 0.8
const NEW_LOOK_BASE_C := 1.0


static func brightness() -> float:
	var e := OS.get_environment("SHARDFALL_BRIGHTNESS")   # screenshots / tests only
	if e != "":
		return clampf(float(e), MIN_B, MAX_B)
	return clampf(float(G.Features.load_state().get("brightness", 1.0)), MIN_B, MAX_B)


static func contrast() -> float:
	return clampf(float(G.Features.load_state().get("contrast", 1.0)), MIN_C, MAX_C)


static func set_brightness(v: float) -> float:
	var d: Dictionary = G.Features.load_state()
	d["brightness"] = snappedf(clampf(v, MIN_B, MAX_B), 0.01)
	G.Features.save_state(d)
	return d["brightness"]


static func set_contrast(v: float) -> float:
	var d: Dictionary = G.Features.load_state()
	d["contrast"] = snappedf(clampf(v, MIN_C, MAX_C), 0.01)
	G.Features.save_state(d)
	return d["contrast"]


static func reset() -> void:
	set_brightness(1.0)
	set_contrast(1.0)


## Nudge brightness by whole steps (used by the Esc menu - / + buttons); returns the new value.
static func step_brightness(dir: int) -> float:
	return set_brightness(brightness() + dir * STEP)


## What the Environment gets: the saved choice times the look's base.
static func effective_brightness(look: String) -> float:
	return brightness() * (NEW_LOOK_BASE_B if look == "new" else 1.0)


static func effective_contrast(look: String) -> float:
	return contrast() * (NEW_LOOK_BASE_C if look == "new" else 1.0)


static var live_env: Environment = null   # set by main.gd so the sliders preview at once
static var live_look := "classic"


## Re-applies the saved values to the running game's Environment (live preview).
static func apply_live() -> void:
	apply(live_env, live_look)


static func apply(env: Environment, look: String) -> void:
	if env == null:
		return
	env.adjustment_enabled = true
	env.adjustment_brightness = effective_brightness(look)
	env.adjustment_contrast = effective_contrast(look)


static func label() -> String:
	return "Brightness: %d%%" % roundi(brightness() * 100.0)
