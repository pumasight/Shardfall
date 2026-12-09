# Shardfall - GPL-3.0-or-later
extends "res://scripts/features/feature_module.gd"
## Weather (#81) and mud as a feature module. Rules stay in scripts/weather.gd (G.Weather).
## `hud` is passed to the static ticks the same way the game always did.

func _init() -> void:
	id = "weather"
	slot = "weather"   # after daynight, as before


func reset(seed: int = -1) -> void:
	G.Weather.reset(seed)


func on_tick(delta: float) -> void:
	G.Weather.tick(G.hud)
	G.Weather.mud_tick(delta, G.hud)


func save_state() -> Dictionary:
	var W = G.Weather
	return {"state": W.state, "next_state": W.next_state,
		"change_at": t_out(W.change_at), "lead": W.lead,
		"forecast_done": W.forecast_done, "forecasts": W.forecasts,
		"last_lead": W.last_lead, "mud": W.mud, "rng": str(W.rng.state)}


func load_state(w: Dictionary) -> void:
	var W = G.Weather
	W.state = int(w["state"])
	W.next_state = int(w["next_state"])
	W.change_at = t_in(float(w["change_at"]))
	W.lead = float(w["lead"])
	W.forecast_done = bool(w["forecast_done"])
	W.forecasts = int(w["forecasts"])
	W.last_lead = float(w["last_lead"])
	W.mud = float(w["mud"])
	W.rng.state = int(w["rng"])


func help_lines() -> Dictionary:
	return {
		"weather": ["Weather changes during a game, with a forecast. Rain and fog reduce what you see.", "on", "everyone", "", ""],
		"mud": ["In rain, off-road ground turns to mud and slows vehicles.", "on", "everyone", "", ""],
	}
