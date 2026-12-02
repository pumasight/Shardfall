# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #59 step 1: save-file format and the scalar part of a game (level, seed, features, phase, slots,
## credits, truce/breakthrough timers, AI roll). Units, buildings and fog memory are added in later steps.
## Plain JSON in user://saves/ so a human can read it. `capture` and `apply` are the only two functions that know
## which G fields are part of a save; new saved state adds one line to each.

const VERSION := 1
const CrystalScript = preload("res://scripts/crystal.gd")
const WreckScript = preload("res://scripts/wreck.gd")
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
		"stats": G.stats.duplicate(true),
		"queues": G.queues.duplicate(true),
		"progress": G.progress.duplicate(true),
		"units": _units_out(),
		"buildings": _buildings_out(),
		"crystals": _crystals_out(),
		"wrecks": _wrecks_out(),
		"ieds": _ieds_out(),
		"explored": Marshalls.raw_to_base64(G.explored.to_byte_array()),
		"systems": _systems_out(),
	}
	# A round trip through JSON turns ints into floats; do it here so capture() always equals a loaded file.
	return JSON.parse_string(JSON.stringify(d))


## Step 2: units, buildings and crystal fields. Orders are not saved (a loaded unit starts idle; harvesters
## start working again). Squads are rebuilt from scratch on load. Wrecks, IEDs and fog memory come in step 3.
static func _units_out() -> Array:
	var out := []
	for u in G.units:
		if is_instance_valid(u) and u.alive:
			out.append({"kind": u.kind, "team": u.team, "x": u.position.x, "y": u.position.y, "z": u.position.z,
				"hp": u.hp, "cargo": u.cargo, "deployed": u.deployed})
	return out


static func _buildings_out() -> Array:
	var out := []
	for b in G.buildings:
		if is_instance_valid(b) and b.alive:
			out.append({"kind": b.kind, "team": b.team, "cx": b.cell0.x, "cy": b.cell0.y, "hp": b.hp,
				"built": b.built, "constructing": b.constructing, "seen": b.seen})
	return out


## Step 3: wrecks (burnt hulls), planted IEDs and the fog memory (G.explored, base64 of the float array).
static func _wrecks_out() -> Array:
	var out := []
	for c in G.crystals:
		if is_instance_valid(c) and c.is_wreck:
			out.append({"x": c.position.x, "z": c.position.z, "amount": c.amount, "life": c._life})
	return out


static func _ieds_out() -> Array:
	var out := []
	for i in G.ieds:
		if is_instance_valid(i) and not i.triggered:
			out.append({"team": i.team, "x": i.position.x, "z": i.position.z, "rev": i.revealed_until.map(_num)})
	return out


static func _crystals_out() -> Array:
	var out := []
	for c in G.crystals:
		if is_instance_valid(c) and not c.is_wreck:
			out.append({"x": c.position.x, "z": c.position.z, "amount": c.amount})
	return out


## Remove everything a save describes, without death effects or score changes.
static func _clear_world() -> void:
	for u in G.units.duplicate():
		if is_instance_valid(u):
			if u.squad != null:
				u.squad.remove(u)
			u.alive = false
			u.queue_free()
	G.units.clear()
	for b in G.buildings.duplicate():
		if is_instance_valid(b):
			G.set_solid(b.cell0, b.size, false)
			b.alive = false
			b.queue_free()
	G.buildings.clear()
	for c in G.crystals:
		if is_instance_valid(c):
			c.queue_free()
	G.crystals.clear()
	G.crystal_cells.clear()
	for i in G.ieds:
		if is_instance_valid(i):
			i.queue_free()
	G.ieds.clear()
	G.squads = [[], []]


static func _restore_world(d: Dictionary, main) -> void:
	_clear_world()
	for e in d["buildings"]:
		var b = main.spawn_building(str(e["kind"]), int(e["team"]), Vector2i(int(e["cx"]), int(e["cy"])), true)
		b.hp = float(e["hp"])
		b.built = float(e["built"])
		b.constructing = bool(e["constructing"])
		b.seen = bool(e["seen"])
		b.vis.scale.y = maxf(0.03, b.built)
		if b.team == G.ENEMY:
			b.visible = b.seen
	for e in d["units"]:
		var u = main.spawn_unit(str(e["kind"]), int(e["team"]), Vector3(float(e["x"]), 0.0, float(e["z"])))
		u.position = Vector3(float(e["x"]), float(e["y"]), float(e["z"]))
		u.hp = float(e["hp"])
		u.cargo = float(e["cargo"])
		u.deployed = bool(e["deployed"])
	for e in d["crystals"]:
		var cr = CrystalScript.new()
		cr.position = Vector3(float(e["x"]), 0.0, float(e["z"]))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2(cr.position.x, cr.position.z))   # same look every load
		cr.setup(rng)
		cr.amount = float(e["amount"])
		cr._refresh()
		main.add_child(cr)
		G.crystals.append(cr)
		G.crystal_cells[G.cell_of(cr.position)] = true
	for e in d.get("wrecks", []):
		var w = WreckScript.make(null, float(e["amount"]), Vector3(float(e["x"]), 0.0, float(e["z"])))
		w._life = float(e["life"])
	for e in d.get("ieds", []):
		var ied = G.IedScript.new()
		ied.setup(int(e["team"]), Vector3(float(e["x"]), 0.0, float(e["z"])))
		for k in 2:
			ied.revealed_until[k] = _unnum(float(e["rev"][k]))
		G.world.add_child(ied)
		G.ieds.append(ied)
	if d.has("explored"):
		G.explored = Marshalls.base64_to_raw(str(d["explored"])).to_float32_array()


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
	_restore_world(d, main)   # first: spawning counts stats and bunker slots, the scalars below overwrite them
	G.stats = d["stats"].duplicate(true)
	G.queues = d["queues"].duplicate(true)
	G.progress = d["progress"].duplicate(true)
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
	_systems_in(d.get("systems", {}))


## Job change #96: the "systems" block (events, surprise feints, recap ledger, war fatigue, illness, weather,
## supply crates). Each system's statics go under one key here; a new system adds one entry to each function.
## Times may be +/-INF, so they go through _t_out/_t_in (JSON has no INF). RNG states are stored as strings
## because JSON numbers cannot hold a 64-bit state exactly.
const EventsScript = preload("res://scripts/events.gd")
const SurpriseScript = preload("res://scripts/surprise.gd")
const RecapScript = preload("res://scripts/recap.gd")
const FatigueScript = preload("res://scripts/fatigue.gd")
const IllnessScript = preload("res://scripts/illness.gd")
const WeatherScript = preload("res://scripts/weather.gd")
const SupplyScript = preload("res://scripts/supply_drop.gd")


static func _t_out(v: float) -> float:
	if is_inf(v):
		return NEVER if v > 0.0 else -NEVER
	return v


static func _t_in(v: float) -> float:
	if v >= NEVER:
		return INF
	if v <= -NEVER:
		return -INF
	return v


## A team-keyed dictionary (team 0 and 1) as a two-entry array.
static func _pair_out(d: Dictionary, default: float) -> Array:
	return [_t_out(float(d.get(0, default))), _t_out(float(d.get(1, default)))]


static func _pair_in(a: Array) -> Dictionary:
	return {0: _t_in(float(a[0])), 1: _t_in(float(a[1]))}


static func _systems_out() -> Dictionary:
	var fields := []
	for a in EventsScript.active:
		var f = a["field"]
		if is_instance_valid(f):
			fields.append({"x": f.position.x, "z": f.position.z, "mult": f.regrow_mult, "end": _t_out(float(a["end"]))})
	return {
		"events": {"count": EventsScript.count, "history": EventsScript.history.duplicate(), "fields": fields,
			"acc": EventsScript._acc, "last_event": _t_out(EventsScript._last_event),
			"last_lost": EventsScript._last_lost, "last_loss_t": EventsScript._last_loss_t,
			"rng": str(EventsScript.rng.state)},
		"surprise": {"count": _pair_out(SurpriseScript.count, 0), "decoys": _pair_out(SurpriseScript.decoys, 0),
			"probes": _pair_out(SurpriseScript.probes, 0), "baits": _pair_out(SurpriseScript.baits, 0),
			"last_t": _pair_out(SurpriseScript._last_t, -INF), "decoy_last_t": _pair_out(SurpriseScript._decoy_last_t, -INF),
			"probe_last_t": _pair_out(SurpriseScript._probe_last_t, -INF), "bait_last_t": _pair_out(SurpriseScript._bait_last_t, -INF)},
		"recap": {"seed_label": RecapScript.seed_label, "entries": RecapScript.entries.duplicate(true),
			"last_text": RecapScript.last_text},
		"fatigue": {"level": FatigueScript.level.duplicate(), "carry": FatigueScript.carry.duplicate()},
		"illness": {"count": IllnessScript.count.duplicate(), "history": IllnessScript.history.duplicate(),
			"last": [_t_out(IllnessScript._last[0]), _t_out(IllnessScript._last[1])], "acc": IllnessScript._acc,
			"spread_left": IllnessScript._spread_left.duplicate(), "spread_count": IllnessScript.spread_count.duplicate(),
			"rng": str(IllnessScript.rng.state)},
		"weather": {"state": WeatherScript.state, "next_state": WeatherScript.next_state,
			"change_at": _t_out(WeatherScript.change_at), "lead": WeatherScript.lead,
			"forecast_done": WeatherScript.forecast_done, "forecasts": WeatherScript.forecasts,
			"last_lead": WeatherScript.last_lead, "mud": WeatherScript.mud, "rng": str(WeatherScript.rng.state)},
		"supply_drop": {"drops": SupplyScript.drops, "collected": SupplyScript.collected.duplicate(),
			"history": SupplyScript.history.duplicate(), "next_t": _t_out(SupplyScript._next_t), "k": SupplyScript._k,
			"spawned_at": SupplyScript._spawned_at, "rng": str(SupplyScript.rng.state)},
	}


static func _systems_in(s: Dictionary) -> void:
	if s.is_empty():
		return
	var e: Dictionary = s["events"]
	EventsScript.count = int(e["count"])
	EventsScript.history = e["history"].duplicate()
	EventsScript.active = []
	for a in e["fields"]:
		var f = _crystal_near(float(a["x"]), float(a["z"]))
		if f != null:
			f.regrow_mult = float(a["mult"])
			EventsScript.active.append({"field": f, "end": _t_in(float(a["end"]))})
	EventsScript._acc = float(e["acc"])
	EventsScript._last_event = _t_in(float(e["last_event"]))
	EventsScript._last_lost = int(e["last_lost"])
	EventsScript._last_loss_t = float(e["last_loss_t"])
	EventsScript.rng.state = int(e["rng"])
	var sr: Dictionary = s["surprise"]
	SurpriseScript.count = _int_pair(sr["count"])
	SurpriseScript.decoys = _int_pair(sr["decoys"])
	SurpriseScript.probes = _int_pair(sr["probes"])
	SurpriseScript.baits = _int_pair(sr["baits"])
	SurpriseScript._last_t = _pair_in(sr["last_t"])
	SurpriseScript._decoy_last_t = _pair_in(sr["decoy_last_t"])
	SurpriseScript._probe_last_t = _pair_in(sr["probe_last_t"])
	SurpriseScript._bait_last_t = _pair_in(sr["bait_last_t"])
	var r: Dictionary = s["recap"]
	RecapScript.seed_label = str(r["seed_label"])
	RecapScript.entries = r["entries"].duplicate(true)
	RecapScript.last_text = str(r["last_text"])
	var f2: Dictionary = s["fatigue"]
	FatigueScript.level = _floats(f2["level"])
	FatigueScript.carry = _floats(f2["carry"])
	var il: Dictionary = s["illness"]
	IllnessScript.count = _ints(il["count"])
	IllnessScript.history = il["history"].duplicate()
	IllnessScript._last = [_t_in(float(il["last"][0])), _t_in(float(il["last"][1]))]
	IllnessScript._acc = float(il["acc"])
	IllnessScript._spread_left = _ints(il["spread_left"])
	IllnessScript.spread_count = _ints(il["spread_count"])
	IllnessScript.rng.state = int(il["rng"])
	var w: Dictionary = s["weather"]
	WeatherScript.state = int(w["state"])
	WeatherScript.next_state = int(w["next_state"])
	WeatherScript.change_at = _t_in(float(w["change_at"]))
	WeatherScript.lead = float(w["lead"])
	WeatherScript.forecast_done = bool(w["forecast_done"])
	WeatherScript.forecasts = int(w["forecasts"])
	WeatherScript.last_lead = float(w["last_lead"])
	WeatherScript.mud = float(w["mud"])
	WeatherScript.rng.state = int(w["rng"])
	var sd: Dictionary = s["supply_drop"]
	SupplyScript.drops = int(sd["drops"])
	SupplyScript.collected = _ints(sd["collected"])
	SupplyScript.history = sd["history"].duplicate()
	SupplyScript._next_t = _t_in(float(sd["next_t"]))
	SupplyScript._k = float(sd["k"])
	SupplyScript._spawned_at = float(sd["spawned_at"])
	SupplyScript.rng.state = int(sd["rng"])


static func _int_pair(a: Array) -> Dictionary:
	return {0: int(a[0]), 1: int(a[1])}


static func _floats(a: Array) -> Array:
	var out := []
	for v in a:
		out.append(float(v))
	return out


## The non-wreck crystal field standing at (x, z), or null (used to re-link saved events to their fields).
static func _crystal_near(x: float, z: float) -> Node:
	for c in G.crystals:
		if is_instance_valid(c) and not c.is_wreck and absf(c.position.x - x) < 0.5 and absf(c.position.z - z) < 0.5:
			return c
	return null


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
