# Shardfall - GPL-3.0-or-later
extends "res://scripts/features/feature_module.gd"
## Supply drop (#85 slice 2) as a feature module. Rules stay in scripts/supply_drop.gd (tests call it directly).
## It runs inside the events step, so the slot is "events" and events.gd asks the registry for it.

func _init() -> void:
	id = "supply_drop"
	slot = "events"


func reset(seed: int = -1) -> void:
	# events.gd passes its own seed; the old offset (+12) lives here now, the env fallback is in the rules script.
	G.Events.SupplyDrop.reset(seed + 12 if seed >= 0 else -1)


func on_tick(delta: float) -> void:
	G.Events.SupplyDrop.tick(delta, G.Events.intensity())


func save_state() -> Dictionary:
	var S = G.Events.SupplyDrop
	return {"drops": S.drops, "collected": S.collected.duplicate(),
		"history": S.history.duplicate(), "next_t": t_out(S._next_t), "k": S._k,
		"spawned_at": S._spawned_at, "rng": str(S.rng.state),
		"crate": S.crate_pos_out()}


func load_state(sd: Dictionary) -> void:
	var S = G.Events.SupplyDrop
	S.drops = int(sd["drops"])
	S.collected = ints(sd["collected"])
	S.history = sd["history"].duplicate()
	S._next_t = t_in(float(sd["next_t"]))
	S._k = float(sd["k"])
	S._spawned_at = float(sd["spawned_at"])
	S.rng.state = int(sd["rng"])
	S.crate_restore(sd.get("crate", null))
