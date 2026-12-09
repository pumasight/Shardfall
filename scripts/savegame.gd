# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #59 step 1: save-file format and the scalar part of a game (level, seed, features, phase, slots,
## credits, truce/breakthrough timers, AI roll). Units, buildings and fog memory are added in later steps.
## Plain JSON in user://saves/ so a human can read it. `capture` and `apply` are the only two functions that know
## which G fields are part of a save; new saved state adds one line to each.

const VERSION := 1
const MapChoice = preload("res://scripts/map_choice.gd")
const CrystalScript = preload("res://scripts/crystal.gd")
const WreckScript = preload("res://scripts/wreck.gd")
const SaveUnits = preload("res://scripts/savegame_units.gd")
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
		"map_choice": MapChoice.tag(main.level.is_empty()),   # #143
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
		"unit_state": SaveUnits.out(),
		"buildings": _buildings_out(),
		"crystals": _crystals_out(),
		"wrecks": _wrecks_out(),
		"ieds": _ieds_out(),
		"explored": Marshalls.raw_to_base64(G.explored.to_byte_array()),
		"systems": _systems_out(main),
	}
	# A round trip through JSON turns ints into floats; do it here so capture() always equals a loaded file.
	return JSON.parse_string(JSON.stringify(d, "", true, true))


## Step 2: units, buildings and crystal fields. Orders are not saved (a loaded unit starts idle; harvesters
## start working again). Squads are rebuilt from scratch on load. Wrecks, IEDs and fog memory come in step 3.
static func _units_out() -> Array:
	var out := []
	for u in G.units:
		if is_instance_valid(u) and u.alive:
			out.append({"kind": u.kind, "team": u.team, "x": u.position.x, "y": u.position.y, "z": u.position.z,
				"hp": u.hp, "cargo": u.cargo, "deployed": u.deployed,
				"rot": u.rotation.y, "turret": u.turret.rotation.y if u.turret != null else 0.0})   # heading: a vehicle that restarts facing 0 turns in place (session 227)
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
			# "t" is the regrowth timer (crystal.gd sim_step): without it a loaded field regrows on a different tick.
			out.append({"x": c.position.x, "z": c.position.z, "amount": c.amount, "t": c._t})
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
		u.rotation.y = float(e.get("rot", 0.0))
		if u.turret != null:
			u.turret.rotation.y = float(e.get("turret", 0.0))
	for e in d["crystals"]:
		var cr = CrystalScript.new()
		cr.position = Vector3(float(e["x"]), 0.0, float(e["z"]))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2(cr.position.x, cr.position.z))   # same look every load
		cr.setup(rng)
		cr.amount = float(e["amount"])
		cr._t = float(e.get("t", 0.0))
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
	_systems_in(d.get("systems", {}), main)
	SaveUnits.restore(d.get("unit_state", []))   # Job change #96: orders, paths, timers (after units exist)


## Job change #96: the "systems" block (events, surprise feints, recap ledger, war fatigue, illness, weather,
## supply crates). Each system's statics go under one key here; a new system adds one entry to each function.
## Times may be +/-INF, so they go through _t_out/_t_in (JSON has no INF). RNG states are stored as strings
## because JSON numbers cannot hold a 64-bit state exactly.
const EventsScript = preload("res://scripts/events.gd")
const SurpriseScript = preload("res://scripts/surprise.gd")
const RecapScript = preload("res://scripts/recap.gd")
const FatigueScript = preload("res://scripts/fatigue.gd")
const IllnessScript = preload("res://scripts/illness.gd")
const PrisonersScript = preload("res://scripts/prisoners.gd")  # #90 slice 2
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


static func _systems_out(main) -> Dictionary:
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
			"probe_last_t": _pair_out(SurpriseScript._probe_last_t, -INF), "bait_last_t": _pair_out(SurpriseScript._bait_last_t, -INF),
			"rngs": SurpriseScript.rng_states_out()},
		"recap": {"seed_label": RecapScript.seed_label, "entries": RecapScript.entries.duplicate(true),
			"last_text": RecapScript.last_text},
		"fatigue": {"level": FatigueScript.level.duplicate(), "carry": FatigueScript.carry.duplicate()},
		"illness": {"count": IllnessScript.count.duplicate(), "history": IllnessScript.history.duplicate(),
			"last": [_t_out(IllnessScript._last[0]), _t_out(IllnessScript._last[1])], "acc": IllnessScript._acc,
			"spread_left": IllnessScript._spread_left.duplicate(), "spread_count": IllnessScript.spread_count.duplicate(),
			"rng": str(IllnessScript.rng.state)},
		"conscience": {"ledger": G.Conscience.ledger.duplicate(true), "used": G.Conscience.used.duplicate(true), "parts": G.Conscience.parts.duplicate(true),
			"pacc": G.Conscience._policy_acc.duplicate(), "hacc": G.Conscience._heal_acc.duplicate()},
		"officer_ties": {"bonds": G.Bonds.vals.duplicate(), "together": G.Bonds.together.duplicate(),
			"d_last": [_t_out(G.Defection.last_t[0]), _t_out(G.Defection.last_t[1])], "d_count": G.Defection.count.duplicate(),
			"d_over": G.Defection.over_count.duplicate(), "d_spare": G.Defection._spare.duplicate()},
		"prisoners": {"held": PrisonersScript.held.duplicate(), "owed": PrisonersScript.upkeep_owed.duplicate(), "policy": PrisonersScript.policy.duplicate()},
		"weather": {"state": WeatherScript.state, "next_state": WeatherScript.next_state,
			"change_at": _t_out(WeatherScript.change_at), "lead": WeatherScript.lead,
			"forecast_done": WeatherScript.forecast_done, "forecasts": WeatherScript.forecasts,
			"last_lead": WeatherScript.last_lead, "mud": WeatherScript.mud, "rng": str(WeatherScript.rng.state)},
		"supply_drop": {"drops": SupplyScript.drops, "collected": SupplyScript.collected.duplicate(),
			"history": SupplyScript.history.duplicate(), "next_t": _t_out(SupplyScript._next_t), "k": SupplyScript._k,
			"spawned_at": SupplyScript._spawned_at, "rng": str(SupplyScript.rng.state),
			"crate": SupplyScript.crate_pos_out()},
		"squads": _squads_out(),
		"base_min": G.Reinforce.base_min.duplicate(),   # #188b (the gather mission itself is transient and dropped)
		"staff": _staff_out(),
		"away": _away_out(),
		"idle_watch": _idle_out(main),
		"grng": str(G.grng.state),   # job change #96b: the gameplay RNG stream position (a string: 64-bit ints lose precision in JSON)
	}


## Job change #96 part 2: squads, staff, away mode and idle watch. A unit is saved as its index in the
## live-unit list (the same order the units are restored in); a squad as its index in its team's list.
static func _live_units() -> Array:
	var out := []
	for u in G.units:
		if is_instance_valid(u) and u.alive:
			out.append(u)
	return out


static func _v_out(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func _v_in(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _squads_out() -> Array:
	var live := _live_units()
	var out := []
	for team in 2:
		var list := []
		for sq in G.squads[team]:
			var mem := []
			for m in sq.members:
				var i: int = live.find(m)
				if i >= 0:
					mem.append(i)
			var db = null
			if sq.defend_b != null and is_instance_valid(sq.defend_b):
				db = [sq.defend_b.cell0.x, sq.defend_b.cell0.y]
			list.append({"name": sq.name, "officer": sq.officer, "rec": sq.rec.duplicate(true), "members": mem,
				"holding": sq.holding, "hold_pos": _v_out(sq.hold_pos), "defend": db, "role": sq.role, "locked": sq.locked, "alone": sq.alone_on_purpose, "objective": _obj_out(sq.objective, live)})
		out.append(list)
	return out


## Job change #111 step 2: a leader's objective; its target is saved as a unit index or a building cell.
static func _obj_out(o: Dictionary, live: Array) -> Dictionary:
	if o.is_empty():
		return {}
	var t = o["target"]
	var ref = null
	if t != null and is_instance_valid(t):
		if o["kind"] == "harvester":
			ref = live.find(t)
		else:
			ref = [t.cell0.x, t.cell0.y]
	return {"kind": o["kind"], "label": o["label"], "pos": _v_out(o["pos"]), "target": ref}


static func _obj_in(e: Dictionary, team: int, live: Array) -> Dictionary:
	if e.is_empty():
		return {}
	var target = null
	var ref = e["target"]
	if ref is Array:
		var cell := Vector2i(int(ref[0]), int(ref[1]))
		for b in G.buildings:
			if is_instance_valid(b) and b.alive and b.cell0 == cell and (b.team == team or e["kind"] == "crossing"):
				target = b
	elif ref != null and int(ref) >= 0 and int(ref) < live.size():
		target = live[int(ref)]
	if target == null and not (e["kind"] in ["home", "hill"]):
		return {}
	return {"kind": str(e["kind"]), "label": str(e["label"]), "pos": _v_in(e["pos"]), "target": target}


static func _squads_in(arr: Array) -> void:
	G.squads = [[], []]
	var live := _live_units()
	for u in live:
		u.squad = null   # spawning already joined units to squads; the saved squads replace those
	for team in mini(2, arr.size()):
		for e in arr[team]:
			var sq = G.SquadScript.new(team, str(e["name"]))
			sq.officer = str(e["officer"])
			sq.rec = e["rec"].duplicate(true)
			for i in e["members"]:
				sq.add(live[int(i)])
			sq.holding = bool(e["holding"])
			sq.hold_pos = _v_in(e["hold_pos"])
			sq.role = str(e["role"])
			sq.locked = bool(e["locked"])
			sq.alone_on_purpose = bool(e.get("alone", false))
			sq.objective = _obj_in(e.get("objective", {}), team, live)
			if sq.objective.get("kind", "") == "harvester":
				sq.escort_pref = sq.objective["target"]
			if e["defend"] != null:
				var cell := Vector2i(int(e["defend"][0]), int(e["defend"][1]))
				for b in G.buildings:
					if is_instance_valid(b) and b.alive and b.team == team and b.cell0 == cell:
						sq.defend_b = b
			G.squads[team].append(sq)


## Staff per team: autonomy, priorities, the pending proposal (its squad by index), and the per-squad timers.
static func _staff_out() -> Array:
	var out := []
	for t in G.staff.size():
		var st = G.staff[t]
		if st == null:
			out.append(null)
			continue
		var sqs: Array = G.squads[t]
		var quiet := []
		for sq in st._quiet_until:
			var i: int = sqs.find(sq)
			if i >= 0:
				quiet.append([i, _t_out(float(st._quiet_until[sq]))])
		var idle := []
		for sq in st._idle_since:
			var i: int = sqs.find(sq)
			if i >= 0:
				idle.append([i, _t_out(float(st._idle_since[sq]))])
		out.append({"autonomy": st.autonomy, "priority": st.priority, "risk": st.risk, "qm_auto": st.qm_auto,
			"autopilot": st.autopilot, "qm_before": st._qm_before, "qm_t": _t_out(st._qm_t),
			"qm_msg_t": _t_out(st._qm_msg_t), "t": _t_out(st._t), "role_t": _t_out(st._role_t),
			"pending": _pend_out(st.pending, sqs), "quiet": quiet, "idle": idle})
	return out


static func _staff_in(arr: Array) -> void:
	for t in mini(G.staff.size(), arr.size()):
		var st = G.staff[t]
		var e = arr[t]
		if st == null or e == null:
			continue
		st.autonomy = str(e["autonomy"])
		st.priority = str(e["priority"])
		st.risk = str(e["risk"])
		st.qm_auto = bool(e["qm_auto"])
		st.autopilot = bool(e["autopilot"])
		st._qm_before = bool(e["qm_before"])
		st._qm_t = _t_in(float(e["qm_t"]))
		st._qm_msg_t = _t_in(float(e["qm_msg_t"]))
		st._t = _t_in(float(e["t"]))
		st._role_t = _t_in(float(e["role_t"]))
		st.pending = _pend_in(e["pending"], t)
		st._quiet_until = {}
		for p in e["quiet"]:
			if int(p[0]) < G.squads[t].size():
				st._quiet_until[G.squads[t][int(p[0])]] = _t_in(float(p[1]))
		st._idle_since = {}
		for p in e["idle"]:
			if int(p[0]) < G.squads[t].size():
				st._idle_since[G.squads[t][int(p[0])]] = _t_in(float(p[1]))


static func _pend_out(p: Dictionary, sqs: Array) -> Dictionary:
	var out := {}
	for k in p:
		var v = p[k]
		if k == "sq":
			out["sq"] = sqs.find(v)
		elif k == "obj":
			out["obj"] = _obj_out(v, _live_units())
		elif v is Vector3:
			out[k] = _v_out(v)
		elif v is float:
			out[k] = _t_out(v)
		else:
			out[k] = v
	return out


## A pending proposal whose squad is gone is dropped (an empty dict means nothing is pending).
static func _pend_in(o: Dictionary, team: int) -> Dictionary:
	var out := {}
	for k in o:
		var v = o[k]
		if k == "sq":
			var i := int(v)
			if i < 0 or i >= G.squads[team].size():
				return {}
			out["sq"] = G.squads[team][i]
		elif k == "pos":
			out[k] = _v_in(v)
		elif k == "obj":
			out[k] = _obj_in(v, team, _live_units())
			if out[k].is_empty():
				return {}
		elif k == "expires" or k == "doctrine_at" or k == "auto_at":
			out[k] = _t_in(float(v))
		else:
			out[k] = v
	return out


static func _away_out() -> Array:
	var out := []
	for t in G.staff.size():
		var st = G.staff[t]
		if st == null or st.away == null:
			out.append(null)
			continue
		var a = st.away
		var taken := []
		for sq in a._taken:
			taken.append(G.squads[t].find(sq))
		out.append({"on": a.on, "trouble": a.trouble, "t": _t_out(a._t), "t0": _t_out(a._t0),
			"start": a._start.duplicate(true), "events": a._events.duplicate(), "taken": taken,
			"saved": a._saved.duplicate(true)})
	return out


static func _away_in(arr: Array) -> void:
	for t in mini(G.staff.size(), arr.size()):
		var st = G.staff[t]
		var e = arr[t]
		if st == null or st.away == null or e == null:
			continue
		var a = st.away
		a.on = bool(e["on"])
		a.trouble = bool(e["trouble"])
		a._t = _t_in(float(e["t"]))
		a._t0 = _t_in(float(e["t0"]))
		a._start = e["start"].duplicate(true)
		a._events = e["events"].duplicate()
		a._taken = []
		for i in e["taken"]:
			if int(i) >= 0 and int(i) < G.squads[t].size():
				a._taken.append(G.squads[t][int(i)])
		a._saved = e["saved"].duplicate(true)


## Idle watch maps are keyed by unit; each is saved as [unit index, value] pairs.
static func _idle_out(main) -> Dictionary:
	var w = main.idle_watch
	var live := _live_units()
	var out := {"assign_runs": w.assign_runs, "reminders": w.reminders, "reminded_t": _t_out(w.reminded_t)}
	for key in ["idle_t", "warned", "assigned", "no_assign", "gone"]:
		var pairs := []
		var m: Dictionary = w.get(key)
		for u in m:
			var i: int = live.find(u)
			if i >= 0:
				pairs.append([i, _t_out(float(m[u]))])
		out[key] = pairs
	var batch := []
	for u in w.last_batch:
		var i: int = live.find(u)
		if i >= 0:
			batch.append(i)
	out["last_batch"] = batch
	return out


static func _idle_in(main, d: Dictionary) -> void:
	var w = main.idle_watch
	var live := _live_units()
	w.assign_runs = int(d["assign_runs"])
	w.reminders = int(d["reminders"])
	w.reminded_t = _t_in(float(d["reminded_t"]))
	for key in ["idle_t", "warned", "assigned", "no_assign", "gone"]:
		var m := {}
		for p in d[key]:
			if int(p[0]) < live.size():
				m[live[int(p[0])]] = _t_in(float(p[1]))
		w.set(key, m)
	var batch: Array = []
	for i in d["last_batch"]:
		if int(i) < live.size():
			batch.append(live[int(i)])
	w.last_batch = batch


static func _systems_in(s: Dictionary, main) -> void:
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
	SurpriseScript.rng_states_in(sr.get("rngs", {}))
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
	var cs: Dictionary = s.get("conscience", {})   # #92; older saves start a fresh record
	if not cs.is_empty():
		G.Conscience.ledger = []
		for ce in cs["ledger"]:
			G.Conscience.ledger.append({"t": float(ce["t"]), "team": int(ce["team"]), "key": String(ce["key"]), "pts": int(ce["pts"])})
		for t in 2:
			G.Conscience.used[t] = {}
			for k in cs["used"][t]:
				G.Conscience.used[t][String(k)] = int(cs["used"][t][k])
			for k in cs["parts"][t]:
				G.Conscience.parts[t][String(k)] = int(cs["parts"][t][k])
		G.Conscience._policy_acc = [float(cs["pacc"][0]), float(cs["pacc"][1])]
		G.Conscience._heal_acc = [float(cs["hacc"][0]), float(cs["hacc"][1])]
	var ot: Dictionary = s.get("officer_ties", {})   # #93e; older saves start with no bonds or departures
	if not ot.is_empty():
		G.Bonds.vals = {}
		for k in ot["bonds"]:
			G.Bonds.vals[String(k)] = float(ot["bonds"][k])
		G.Bonds.together = {}
		for k in ot["together"]:
			G.Bonds.together[String(k)] = float(ot["together"][k])
		G.Defection.last_t = [_t_in(float(ot["d_last"][0])), _t_in(float(ot["d_last"][1]))]
		G.Defection.count = _ints(ot["d_count"])
		G.Defection.over_count = _ints(ot["d_over"])
		G.Defection._spare = _ints(ot["d_spare"])
	var pr: Dictionary = s.get("prisoners", {})   # old saves have no holding state
	if not pr.is_empty():
		PrisonersScript.held = [int(pr["held"][0]), int(pr["held"][1])]
		PrisonersScript.upkeep_owed = [float(pr["owed"][0]), float(pr["owed"][1])]
		if pr.has("policy"):   # slice 3; older saves keep the Fair default
			PrisonersScript.policy = [String(pr["policy"][0]), String(pr["policy"][1])]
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
	SupplyScript.crate_restore(sd.get("crate", null))
	# Squads first: staff and away refer to squads by index, idle watch to units.
	_squads_in(s.get("squads", [[], []]))
	var bm: Array = s.get("base_min", [])
	for t in mini(2, bm.size()):
		G.Reinforce.base_min[t] = clampi(int(bm[t]), 0, G.Reinforce.BASE_MIN_MAX)
	G.Reinforce.mission = [{}, {}]
	_staff_in(s.get("staff", []))
	_away_in(s.get("away", []))
	_idle_in(main, s["idle_watch"])
	G.grng.state = int(str(s.get("grng", G.grng.state)))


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


## Slot names: "quick" is the normal folder; "t:quick" is the testing folder (Testing mode, #151).
## Reading never crosses over by itself; writing in Testing mode only ever goes to the testing folder.
static var testing_dir := "user://testing-saves/"


static func slot(name: String) -> String:
	return ("t:" + name) if G.Features.testing() else name


static func folder_of(slot_name: String) -> String:
	return testing_dir if slot_name.begins_with("t:") else dir


static func path_of(slot_name: String) -> String:
	return folder_of(slot_name) + slot_name.trim_prefix("t:") + ".json"


static func write(d: Dictionary, slot_name: String) -> bool:
	DirAccess.make_dir_recursive_absolute(folder_of(slot_name))
	var f := FileAccess.open(path_of(slot_name), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t", true, true))   # full precision: default JSON drops float digits, which broke exact resume
	return true


## Empty Dictionary when the slot is missing, unreadable or from a newer version.
static func read(slot_name: String) -> Dictionary:
	if not FileAccess.file_exists(path_of(slot_name)):
		return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(path_of(slot_name)))
	if typeof(v) != TYPE_DICTIONARY or int(v.get("version", 0)) != VERSION:
		return {}
	return v


static func exists(slot_name: String) -> bool:
	return not read(slot_name).is_empty()
