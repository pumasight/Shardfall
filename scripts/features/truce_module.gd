# Shardfall - GPL-3.0-or-later
extends "res://scripts/features/feature_module.gd"
## Truces (#51) as a feature module. The rules stay in scripts/truce.gd (G.Truce, used by many files);
## this module only plugs them into the registry: reset, tick, save and help.

func _init() -> void:
	id = "truce"
	slot = "truce"   # runs where Truce.tick used to run, before fatigue


func reset(seed: int = -1) -> void:
	G.Truce.reset(seed)


func on_tick(delta: float) -> void:
	G.Truce.tick(delta)


func save_state() -> Dictionary:
	var T = G.Truce
	return {
		"active": T.active, "next_start": t_out(T.next_start), "end_at": t_out(T.end_at),
		"warn_at": t_out(T.warn_at), "start_t": T.start_t, "count": T.count,
		"breaker": T.breaker, "rng_state": str(T.rng.state),
	}


func load_state(d: Dictionary) -> void:
	var T = G.Truce
	T.active = bool(d["active"])
	T.next_start = t_in(float(d["next_start"]))
	T.end_at = t_in(float(d["end_at"]))
	T.warn_at = t_in(float(d["warn_at"]))
	T.start_t = float(d["start_t"])
	T.count = int(d["count"])
	T.breaker = int(d["breaker"])
	T.rng.state = int(d["rng_state"])


func help_lines() -> Dictionary:
	return {
		"truce": ["Either side can offer a truce that pauses the fighting for a while.", "on", "everyone", "", ""],
		"truce_border": ["Draws a thin frame round the screen: dashed green in a truce, solid red at war.", "on", "everyone", "", ""],
		"truce_rules": ["During a truce, units may not enter the other side's no-go zone.", "on", "everyone", "", ""],
	}
