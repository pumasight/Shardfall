# Shardfall - GPL-3.0-or-later
extends RefCounted
## Base class of a feature module (job #189d step 6). Copy it, override what you need, register the
## module in registry.gd. Everything is optional; the defaults do nothing.
## A module is the ONE place that knows how a feature ticks, resets, saves and explains itself.
## The feature's own rules can stay in a static script next to it (tests call those directly).

const NEVER := 1.0e18   # JSON has no INF; "never" is stored as this (same number the save file uses)

## Short unique name, also the key in the save file. Set it in the subclass.
var id := ""
## Where in the sim tick this module runs: a slot name the registry is asked to run. Keep the old order!
var slot := ""


## Start of a game. `seed` < 0 = random / from SHARDFALL_SEED.
func reset(_seed: int = -1) -> void:
	pass


## One sim step (fixed timestep). Use `G.time`, never the wall clock.
func on_tick(_delta: float) -> void:
	pass


## State for the save file (JSON-safe: no INF, RNG state as a String). Empty = nothing to save.
func save_state() -> Dictionary:
	return {}


func load_state(_d: Dictionary) -> void:
	pass


## F4 option help: option id -> [what, default, who, choices, cost] (same 5 parts as options_help.gd).
func help_lines() -> Dictionary:
	return {}


## Helpers so a module never needs savegame.gd.
static func t_out(v: float) -> float:
	if is_inf(v):
		return NEVER if v > 0.0 else -NEVER
	return v


static func t_in(v: float) -> float:
	if v >= NEVER:
		return INF
	if v <= -NEVER:
		return -INF
	return v


static func ints(a: Array) -> Array:
	var out := []
	for v in a:
		out.append(int(v))
	return out
