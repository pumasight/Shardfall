# Shardfall - GPL-3.0-or-later
## Job change #33 Morale: one army-wide value per team (0-100) that follows how the war is going, plus a small
## personal offset per unit. Single source of truth: other scripts only call `Morale.add(team, amount, reason)`.
## Team-neutral. Effects: Fired up / Steady / Shaken / Routing.
extends RefCounted

const START := 60.0
const BASELINE := 60.0
const DECAY_PER_SEC := 0.05        # slow drift back toward the baseline
const MAX_DROP_PER_MIN := 30.0     # no death spiral
const FIRED_UP := 75.0
const SHAKEN := 40.0
const ROUTING := 20.0
const RALLY := 35.0
const FIRED_SPEED := 1.10
const FIRED_ROF := 1.10            # rate of fire multiplier (reload time is divided by it)
const SHAKEN_ROF := 0.90
const RETREAT_SHIFT := 0.10        # added to the retreat HP fraction while shaken (half of it taken off when fired up)
const ROUT_PER_TICK := 0.06        # chance per 0.25 s that a routing unit actually breaks and runs
const SHOT_IN_BACK := 1.5        # Tim 2026-12-24: damage taken by a routing unit while it is running
const HISTORY := 12

static var value := [START, START]
static var base := [BASELINE, BASELINE]
static var drops := [[], []]       # [[time, amount], ...] downward moves in the last minute
static var events := [[], []]      # last few "t=.. +x reason" lines for F3
static var routs := [0, 0]         # units that broke (lab and test counts)


static func reset() -> void:
	value = [START, START]
	base = [BASELINE, BASELINE]
	drops = [[], []]
	events = [[], []]
	routs = [0, 0]


static func on() -> bool:
	return G.Features.on("morale")


## Move a team's morale. The downward swing is capped per minute.
static func add(team: int, amount: float, reason: String) -> void:
	if not on() or amount == 0.0:
		return
	if amount < 0.0:
		var d: Array = drops[team]
		d = d.filter(func(x): return G.time - float(x[0]) < 60.0)
		var used := 0.0
		for x in d:
			used += float(x[1])
		amount = -minf(-amount, maxf(0.0, MAX_DROP_PER_MIN - used))
		if amount < 0.0:
			d.append([G.time, -amount])
		drops[team] = d
		if amount == 0.0:
			return
	var before: float = value[team]
	value[team] = clampf(before + amount, 0.0, 100.0)
	var ev: Array = events[team]
	ev.append("t=%d %+.1f %s" % [int(G.time), amount, reason])
	if ev.size() > HISTORY:
		ev.pop_front()
	_announce(team, before, value[team])


static func tick(delta: float) -> void:
	if not on():
		return
	for t in 2:
		var v: float = value[t]
		var b: float = base[t]
		value[t] = v + clampf(b - v, -DECAY_PER_SEC * delta, DECAY_PER_SEC * delta)


static func word(team: int) -> String:
	return word_of(value[team])


static func word_of(v: float) -> String:
	if v >= FIRED_UP:
		return "Fired up"
	if v >= SHAKEN:
		return "Steady"
	if v >= ROUTING:
		return "Shaken"
	return "Routing"


## A unit's own morale: army value + a fixed personal offset (some are braver) + rank + a friendly bunker close by.
static func unit_value(u) -> float:
	if not on():
		return 60.0
	var v := _value_without_bunker(u)
	var b = G.nearest_building(u.team, "bunker", u.position)
	if b != null and b.position.distance_to(u.position) < 15.0:
		v += BUNKER_BONUS
	return clampf(v, 0.0, 100.0)


const BUNKER_BONUS := 5.0


## Everything in unit_value except the nearby-bunker bonus and the final clamp. Morale must be on.
static func _value_without_bunker(u) -> float:
	# Personal noise from the unit's place in G.units, NOT its instance id: ids differ between runs and broke replays.
	# u._uidx remembers the last place found, so the common case is one comparison instead of a list search.
	var i: int = u._uidx
	if i < 0 or i >= G.units.size() or G.units[i] != u:
		i = G.units.find(u)
		u._uidx = i
	var off := float((maxi(i, 0) * 7919) % 17) - 8.0
	var v: float = float(value[u.team]) + off + G.Rank.morale_bonus(u)
	if u.squad != null and not u.squad.rec.is_empty():
		v += G.OfficerScript.morale_offset(u.squad.rec)   # #93b: an officer in conflict drags his squad down
		v += G.Bonds.morale_for(u.squad)   # #93d: Close neighbours steady it, Rival ones unsettle it
	return v


static func speed_mult(u) -> float:
	if not on():
		return 1.0
	# Same answer as unit_value(u) >= FIRED_UP, but the bunker search (a loop over all buildings) only runs
	# when the bunker's +5 could decide it (this runs for every moving unit every tick).
	var v := _value_without_bunker(u)
	if v >= FIRED_UP:
		return FIRED_SPEED
	if v + BUNKER_BONUS < FIRED_UP:
		return 1.0
	return FIRED_SPEED if unit_value(u) >= FIRED_UP else 1.0


static func reload_mult(u) -> float:
	if not on():
		return 1.0
	var v := unit_value(u)
	if v >= FIRED_UP:
		return 1.0 / FIRED_ROF
	if v < SHAKEN:
		return 1.0 / SHAKEN_ROF
	return 1.0


static func retreat_hp(u, basic: float) -> float:
	if not on():
		return basic
	var v := unit_value(u)
	if v >= FIRED_UP:
		return basic - RETREAT_SHIFT * 0.5
	if v < SHAKEN:
		return basic + RETREAT_SHIFT
	return basic


## A rout has a price (both sides): while a broken unit is on the run, every hit on it counts for more.
static func rout_mult(e) -> float:
	return SHOT_IN_BACK if e.routed and on() and e.get("moving") == true else 1.0


## Every unit think tick: a routing unit may break and run for home; a rallied one stops being routed.
static func think_unit(u) -> void:
	if not on() or (u.weapon == "" and u.kind != "harvester"):
		return
	var v := unit_value(u)
	if u.routed:
		if v >= RALLY:
			u.routed = false
		return
	if v < ROUTING and u.order != "move" and G.grng.randf() < ROUT_PER_TICK:
		u.routed = true
		routs[u.team] += 1
		u.hold_ground = false
		u._retreat()
		if u.team == G.PLAYER and G.hud != null and routs[u.team] % 4 == 1:
			G.hud.message("Our troops are breaking! Running men take 50% more damage.", Color(1.0, 0.5, 0.4))


static func _announce(team: int, before: float, after: float) -> void:
	if team != G.PLAYER or G.hud == null:
		return
	var a := word_of(before)
	var b := word_of(after)
	if a != b:
		G.hud.message("Army morale: %s" % b, Color(0.9, 0.9, 0.5))


## Kill and loss events, one place (entity.gd calls this on every death).
static func on_death(victim, attacker) -> void:
	if not on():
		return
	var w := clampf(float(victim.stats.get("cost", 100)) / 250.0, 0.3, 4.0)
	if victim.is_building:
		w = 3.0 if victim.kind in ["refinery", "power", "hq"] else 1.5
	elif victim.kind == "harvester":
		w = 3.0
	add(victim.team, -w, "lost %s" % victim.kind)
	if is_instance_valid(attacker) and "team" in attacker and attacker.team != victim.team:
		add(attacker.team, w * 0.8, "killed %s" % victim.kind)
