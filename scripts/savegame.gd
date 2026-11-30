# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #59 step 1: save-file format and the scalar part of a game (level, seed, features, phase, slots,
## credits, truce/breakthrough timers, AI roll). Units, buildings and fog memory are added in later steps.
## Plain JSON in user://saves/ so a human can read it. `capture` and `apply` are the only two functions that know
## which G fields are part of a save; new saved state adds one line to each.

const VERSION := 1
const NEVER := 1.0e18   # JSON has no INF, so "never" is stored as this number
static var dir := "user://saves/"


static func _num(v: float) -> float:
	return NEVER if is_inf(v) else v


static func _unnum(v: float) -> float:
	return INF if v >= NEVER else v


## Everything that identifies and continues the running game, as a JSON-safe Dictionary.
static func capture(main) -> Dictionary:
	var d := {
		"version": VERSION,
		"level_id": int(main.level.get("id", 0)),
		"map": OS.get_environment("SHARDFALL_MAP"),
		"seed": OS.get_environment("SHARDFALL_SEED"),
		"map_seed": OS.get_environment("SHARDFALL_MAP_SEED"),
		"time": G.time,
		"money": G.money.duplicate(),
		"earned": G.earned.duplicate(),
		"lost": G.lost.duplicate(),
		"bunker_used": G.bunker_used.duplicate(true),
		"spy_used": G.spy_used.duplicate(),
		"features": G.Features._snap.duplicate(true),
		"truce": {
			"active": G.Truce.active, "next_start": _num(G.Truce.next_start), "end_at": _num(G.Truce.end_at),
			"warn_at": _num(G.Truce.warn_at), "start_t": G.Truce.start_t, "count": G.Truce.count,
			"breaker": G.Truce.breaker, "rng_state": str(G.Truce.rng.state),
		},
		"breakthrough": {
			"next_start": _num(G.Breakthrough.next_start), "count": G.Breakthrough.count,
			"history": G.Breakthrough.history.duplicate(), "slot": _slots_out(),
			"rng_state": str(G.Breakthrough.rng.state),
		},
		"ai": {"intel": main.ai.intel, "general": main.ai.general},
	}
	# A round trip through JSON turns ints into floats; do it here so capture() always equals a loaded file.
	return JSON.parse_string(JSON.stringify(d))


static func _slots_out() -> Array:
	var out := []
	for s in G.Breakthrough.slot:
		var c: Dictionary = s.duplicate(true)
		if c.has("end"):
			c["end"] = _num(float(c["end"]))
		out.append(c)
	return out


## Put the saved scalars back into the running game.
static func apply(d: Dictionary, main) -> void:
	G.time = float(d["time"])
	G.money = _ints(d["money"])
	G.earned = _ints(d["earned"])
	G.lost = _ints(d["lost"])
	G.bunker_used = [_bools(d["bunker_used"][0]), _bools(d["bunker_used"][1])]
	G.spy_used = _bools(d["spy_used"])
	G.Features._snap = d["features"].duplicate(true)
	G.Features._snap_loaded = true
	var t: Dictionary = d["truce"]
	G.Truce.active = bool(t["active"])
	G.Truce.next_start = _unnum(float(t["next_start"]))
	G.Truce.end_at = _unnum(float(t["end_at"]))
	G.Truce.warn_at = _unnum(float(t["warn_at"]))
	G.Truce.start_t = float(t["start_t"])
	G.Truce.count = int(t["count"])
	G.Truce.breaker = int(t["breaker"])
	G.Truce.rng.state = int(t["rng_state"])
	var b: Dictionary = d["breakthrough"]
	G.Breakthrough.next_start = _unnum(float(b["next_start"]))
	G.Breakthrough.count = int(b["count"])
	G.Breakthrough.history = _ints(b["history"])
	G.Breakthrough.slot = []
	for s in b["slot"]:
		var c: Dictionary = s.duplicate(true)
		if c.has("end"):
			c["end"] = _unnum(float(c["end"]))
		G.Breakthrough.slot.append(c)
	G.Breakthrough.rng.state = int(b["rng_state"])
	main.ai.intel = int(d["ai"]["intel"])
	main.ai.general = str(d["ai"]["general"])


static func _ints(a: Array) -> Array:
	var out := []
	for v in a:
		out.append(int(v))
	return out


static func _bools(a: Array) -> Array:
	var out := []
	for v in a:
		out.append(bool(v))
	return out


static func path_of(slot: String) -> String:
	return dir + slot + ".json"


static func write(d: Dictionary, slot: String) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(path_of(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	return true


## Empty Dictionary when the slot is missing, unreadable or from a newer version.
static func read(slot: String) -> Dictionary:
	if not FileAccess.file_exists(path_of(slot)):
		return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(path_of(slot)))
	if typeof(v) != TYPE_DICTIONARY or int(v.get("version", 0)) != VERSION:
		return {}
	return v


static func exists(slot: String) -> bool:
	return not read(slot).is_empty()
