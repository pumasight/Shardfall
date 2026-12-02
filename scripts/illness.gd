# Shardfall - GPL-3.0-or-later
extends RefCounted
## Illness among the troops, slice 1 (Job change #86).
## Now and then a few troopers in one spot fall sick: they walk slower and hit softer for 60-90 s,
## then recover by themselves. Nobody dies from it. Only the owner is warned (the enemy's sickness
## stays hidden, same rule as the player's), and the recap timeline records both sides.
## Rare: at most one outbreak per side per ~8 game minutes, never in the first 5 minutes.
## Follows the #85 intensity (SHARDFALL_EVENTS=0 or test runs = off) and the `illness` feature switch.
## Own seeded RNG (like Events), so games without it keep their old random stream.
## Slice 2 adds the sick tint and the squad flag (unit.gd, squad panel). Slice 3: spread to close
## healthy troopers, capped at MAX_SICK new cases per outbreak. Slice 4: resting near own buildings halves
## the time. Medics (#27) will cure faster later (no medic healing exists yet).

const FIRST_MIN := 300.0       # no outbreaks in the first five minutes
const GAP_MIN := 480.0         # per side: about one outbreak per eight minutes on average
const ROLL_PER_SEC := 1.0 / 480.0
const SICK_MIN := 60.0
const SICK_MAX := 90.0
const MAX_SICK := 3            # cap per outbreak (spread stays small)
const RADIUS := 12.0           # sick troopers come from one spot
const SPEED_MULT := 0.75
const DMG_MULT := 0.8
const SPREAD_RADIUS := 6.0     # a sick trooper can pass it to a healthy one this close
const SPREAD_PER_SEC := 0.04   # chance per sick trooper per game second (small, readable)
const REST_RADIUS := 16.0      # Slice 4: a sick trooper this close to its own building rests and recovers twice as fast

static var rng := RandomNumberGenerator.new()
static var count := [0, 0]     # outbreaks per side (lab counts)
static var history: Array = []  # "t=123 side=0 n=2" strings, oldest first
static var _last := [-INF, -INF]
static var _acc := 0.0
static var _spread_left := [0, 0]  # new cases each side may still get from its last outbreak
static var spread_count := [0, 0]  # lab counts: cases caused by spread, per side


static func reset(seed: int = -1) -> void:
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED")) + 13
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	count = [0, 0]
	history = []
	_last = [-INF, -INF]
	_acc = 0.0
	_spread_left = [0, 0]
	spread_count = [0, 0]


## Lab only (SHARDFALL_AIVAI_ILLNESS=1): turns the roll on at normal strength in AI-vs-AI runs,
## where events are off by default. =0 forces it off even if events are on.
static func _lab_env() -> String:
	return OS.get_environment("SHARDFALL_AIVAI_ILLNESS")


## Intensity used by the roll: the #85 events intensity, or 1.0 when the lab flag asks for it.
static func _mult() -> float:
	var k := G.Events.intensity()
	if k <= 0.0 and _lab_env() == "1":
		k = 1.0
	return k


static func on() -> bool:
	if _lab_env() == "0":
		return false
	return _mult() > 0.0 and G.Features.on("illness")


## Called every game physics step; does its work once per game second.
static func tick(delta: float) -> void:
	_acc += delta
	if _acc < 1.0:
		return
	_acc -= 1.0
	_recover()
	if not on() or G.time < FIRST_MIN:
		return
	_spread()
	# Both sides roll every second (fixed order), so the stream does not depend on who has troops.
	for side in 2:
		var roll := rng.randf()
		if G.time - _last[side] < GAP_MIN:
			continue
		if roll < ROLL_PER_SEC * _mult():
			outbreak(side)


## Speed and damage multipliers read by unit.gd.
static func speed_mult(u) -> float:
	return SPEED_MULT if u.sick_until > 0.0 else 1.0


static func dmg_mult(u) -> float:
	return DMG_MULT if u.sick_until > 0.0 else 1.0


## Picks one trooper of the side as the seed, then up to MAX_SICK troopers near it fall sick.
static func outbreak(side: int) -> int:
	var pool: Array = []
	for u in G.units:
		if is_instance_valid(u) and u.team == side and u.armor == "infantry" and u.hp > 0.0 and u.sick_until < 0.0:
			pool.append(u)
	if pool.is_empty():
		return 0
	var seed_u = pool[rng.randi() % pool.size()]
	var want := 1 + rng.randi() % MAX_SICK
	var hit := []
	for u in pool:
		if hit.size() >= want:
			break
		if u.position.distance_to(seed_u.position) <= RADIUS:
			hit.append(u)
	for u in hit:
		u.sick_until = G.time + rng.randf_range(SICK_MIN, SICK_MAX)
	_last[side] = G.time
	_spread_left[side] = MAX_SICK
	count[side] += 1
	history.append("t=%d side=%d n=%d" % [int(G.time), side, hit.size()])
	var who := "player" if side == G.PLAYER else "enemy"
	G.Recap.note("illness", who, "%d troopers fell sick" % hit.size())
	if side == G.PLAYER and G.hud != null:
		var sq = seed_u.squad
		var where: String = sq.name if sq != null and sq.name != "" else "one group"
		G.hud.message("Fever in %s: %d troopers sick for about a minute (slower, weaker)." % [where, hit.size()], Color(0.8, 1.0, 0.6))
	return hit.size()


## Sick troopers may pass it to a healthy trooper of their own side close by.
## Capped by _spread_left, so one outbreak can never grow past its cap; no spread across teams.
static func _spread() -> void:
	for u in G.units:
		if not (is_instance_valid(u) and u.sick_until > 0.0 and u.hp > 0.0 and u.armor == "infantry"):
			continue
		var side: int = u.team
		if _spread_left[side] <= 0 or rng.randf() >= SPREAD_PER_SEC:
			continue
		for v in G.units:
			if is_instance_valid(v) and v != u and v.team == side and v.armor == "infantry" \
					and v.hp > 0.0 and v.sick_until < 0.0 and v.position.distance_to(u.position) <= SPREAD_RADIUS:
				v.sick_until = G.time + rng.randf_range(SICK_MIN, SICK_MAX)
				_spread_left[side] -= 1
				spread_count[side] += 1
				break


## Slice 4: troopers resting near their own building (barracks, base) lose one extra second of
## sickness per second, so the rest is twice as fast. Same rule for both sides; no cost to the owner.
static func resting(u) -> bool:
	if not (is_instance_valid(u) and u.sick_until > 0.0):
		return false
	for b in G.buildings:
		if is_instance_valid(b) and b.team == u.team and b.hp > 0.0 and b.position.distance_to(u.position) <= REST_RADIUS:
			return true
	return false


static func _recover() -> void:
	for u in G.units:
		if not is_instance_valid(u) or u.sick_until <= 0.0:
			continue
		if resting(u):
			u.sick_until -= 1.0
		if G.time >= u.sick_until:
			u.sick_until = -1.0
