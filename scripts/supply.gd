# Shardfall - GPL-3.0-or-later
extends RefCounted
## Supply lines, stage 1 (docs/design/SUPPLY.md): every fighter carries supply (Unit.supply, 0-100), shown per squad.
## Firing drains it fast, marching slowly, standing not at all; it refills near the Command Center. Low and empty men
## fire slower but walk as fast as ever, so a starved squad can pull back. Same rule for both sides, no dice.

const FROM_LEVEL := 5           # campaign levels before this one play without supply
const FIGHT_SECS := 90.0        # steady firing from full to empty
const MARCH_SECS := 900.0       # marching from full to empty
const REFILL_SECS := 30.0       # empty to full at base
const BASE_RADIUS := 45.0       # m around the Command Center
const LOW := 30.0
const LOW_RATE := 0.75          # rate of fire below LOW
const OUT_RATE := 0.3           # rate of fire at zero
const WARN_GAP := 30.0          # s between two warnings about the same squad
const NO_NEED := ["scout", "airscout", "spy", "bomber"]   # and everyone without a weapon

static var _warned := {}        # squad -> game time of its last warning (messages only)


static func reset() -> void:
	_warned = {}


static func on() -> bool:
	if not G.Features.on("supply"):
		return false
	var id: int = preload("res://scripts/levels.gd").chosen
	return id == 0 or (id >= FROM_LEVEL and id <= 100)   # 0 = skirmish; 101 and up are the short drills


static func uses(u) -> bool:
	return u.weapon != "" and not u.kind in NO_NEED


## One shot that took `secs` of steady firing.
static func fired(u, secs: float) -> void:
	if on() and uses(u):
		u.supply = maxf(0.0, u.supply - 100.0 * secs / FIGHT_SECS)


static func reload_mult(u) -> float:
	if u.supply >= LOW or not on() or not uses(u):
		return 1.0
	return 1.0 / (OUT_RATE if u.supply <= 0.0 else LOW_RATE)


## Every sim tick from g.gd; the work is done once a game second (no timer to save).
static func tick(delta: float) -> void:
	if fposmod(G.time, 1.0) < delta and on():
		second()


static func second() -> void:
	for team in 2:
		var hq := G.buildings_of(team).filter(func(b): return b.kind == "hq" and b.alive)
		for u in G.units_of(team):
			if not u.alive or not uses(u):
				continue
			if hq.any(func(b): return b.position.distance_to(u.position) <= BASE_RADIUS):
				u.supply = minf(100.0, u.supply + 100.0 / REFILL_SECS)
			else:
				u.supply = maxf(0.0, u.supply - 100.0 * u.march_t / MARCH_SECS)
			u.march_t = 0.0
	_warn()


## Average supply of the squad's fighters, or -1 when nobody in it needs any.
static func of_squad(sq) -> float:
	return of_men(sq.living())


static func of_men(list: Array) -> float:
	var men: Array = list.filter(func(m): return uses(m))
	if men.is_empty():
		return -1.0
	return men.reduce(func(sum, m): return sum + m.supply, 0.0) / men.size()


## "Low on supply" / "Out of supply", or "" when the squad is fine.
static func word(sq) -> String:
	var s := of_squad(sq)
	if s < 0.0 or s >= LOW:
		return ""
	return "out of supply" if s < 1.0 else "low on supply"


static func _warn() -> void:
	for sq in G.squads_for(G.PLAYER):
		var w := word(sq)
		if w != "" and G.time - _warned.get(sq, -INF) >= WARN_GAP:
			_warned[sq] = G.time
			G.hud.alert("%s is %s." % [sq.name, w], Color(1.0, 0.8, 0.4), sq._centre())
