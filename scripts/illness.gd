# Shardfall - GPL-3.0-or-later
extends RefCounted
## Illness among the troops, slice 1 (Job change #86).
## Now and then a few troopers in one spot fall sick: they walk slower and hit softer for 60-90 s,
## then recover by themselves. Nobody dies from it. Only the owner is warned (the enemy's sickness
## stays hidden, same rule as the player's), and the recap timeline records both sides.
## Rare: at most one outbreak per side per ~8 game minutes, never in the first 5 minutes.
## Follows the #85 intensity (SHARDFALL_EVENTS=0 or test runs = off) and the `illness` feature switch.
## Own seeded RNG (like Events), so games without it keep their old random stream.
## Medics (#27, not built yet) will cure faster; slice 2 adds the sick tint and spread.

const FIRST_MIN := 300.0       # no outbreaks in the first five minutes
const GAP_MIN := 480.0         # per side: about one outbreak per eight minutes on average
const ROLL_PER_SEC := 1.0 / 480.0
const SICK_MIN := 60.0
const SICK_MAX := 90.0
const MAX_SICK := 3            # cap per outbreak (spread stays small)
const RADIUS := 12.0           # sick troopers come from one spot
const SPEED_MULT := 0.75
const DMG_MULT := 0.8

static var rng := RandomNumberGenerator.new()
static var count := [0, 0]     # outbreaks per side (lab counts)
static var history: Array = []  # "t=123 side=0 n=2" strings, oldest first
static var _last := [-INF, -INF]
static var _acc := 0.0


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


static func on() -> bool:
	return G.Events.intensity() > 0.0 and G.Features.on("illness")


## Called every game physics step; does its work once per game second.
static func tick(delta: float) -> void:
	_acc += delta
	if _acc < 1.0:
		return
	_acc -= 1.0
	_recover()
	if not on() or G.time < FIRST_MIN:
		return
	# Both sides roll every second (fixed order), so the stream does not depend on who has troops.
	for side in 2:
		var roll := rng.randf()
		if G.time - _last[side] < GAP_MIN:
			continue
		if roll < ROLL_PER_SEC * G.Events.intensity():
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
	count[side] += 1
	history.append("t=%d side=%d n=%d" % [int(G.time), side, hit.size()])
	var who := "player" if side == G.PLAYER else "enemy"
	G.Recap.note("illness", who, "%d troopers fell sick" % hit.size())
	if side == G.PLAYER and G.hud != null:
		var sq = seed_u.squad
		var where: String = sq.name if sq != null and sq.name != "" else "one group"
		G.hud.message("Fever in %s: %d troopers sick for about a minute (slower, weaker)." % [where, hit.size()], Color(0.8, 1.0, 0.6))
	return hit.size()


static func _recover() -> void:
	for u in G.units:
		if is_instance_valid(u) and u.sick_until > 0.0 and G.time >= u.sick_until:
			u.sick_until = -1.0
