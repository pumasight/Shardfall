# Shardfall - GPL-3.0-or-later
extends RefCounted
## The one list of feature modules (job #189d step 6). To add a feature: write scripts/features/<name>.gd
## (see docs/MODULES.md), add one preload line and one entry to _build(). The game then calls it in a fixed
## order: reset at game start, on_tick at its slot, save_state/load_state with the save file, help_lines for F4.

const WeatherModule = preload("res://scripts/features/weather_module.gd")
const TruceModule = preload("res://scripts/features/truce_module.gd")
const SupplyDropModule = preload("res://scripts/features/supply_drop_module.gd")

static var _list: Array = []


## The modules, in the fixed order they run (the order is part of determinism: do not shuffle).
static func modules() -> Array:
	if _list.is_empty():
		_list = [TruceModule.new(), SupplyDropModule.new(), WeatherModule.new()]
	return _list


static func get_module(id: String):
	for m in modules():
		if m.id == id:
			return m
	return null


## Reset one module by id (g.gd resets truce and weather at their old places in G.reset, to keep the order).
static func reset_one(id: String, seed: int = -1) -> void:
	var m = get_module(id)
	if m != null:
		m.reset(seed)


static func reset_all(seed: int = -1) -> void:
	for m in modules():
		m.reset(seed)


## Run the modules that belong to one slot of the sim tick (slots are named where the game calls this).
static func tick(slot: String, delta: float) -> void:
	for m in modules():
		if m.slot == slot:
			m.on_tick(delta)


## id -> saved dictionary, for modules with something to save.
static func save_all() -> Dictionary:
	var out := {}
	for m in modules():
		var s: Dictionary = m.save_state()
		if not s.is_empty():
			out[m.id] = s
	return out


## Load what save_all wrote. A module missing from the dictionary is left as reset() made it.
static func load_all(d: Dictionary) -> void:
	for m in modules():
		if d.has(m.id):
			m.load_state(d[m.id])


## All modules' F4 help entries merged (options_help.gd reads this).
static func help_lines() -> Dictionary:
	var out := {}
	for m in modules():
		out.merge(m.help_lines())
	return out
