# Shardfall - GPL-3.0-or-later
extends RefCounted
## Random events, slice 1 (Job change #85): crystal surge and crystal blight.
## Now and then ONE shard field either regrows fast (surge) or stops regrowing (blight) for two minutes.
## Fields belong to nobody, so an event helps and hurts both sides alike (fair by design).
## The rate rises in a stalemate (no losses for STALE_AFTER seconds): that is what breaks dead draws.
## Own seeded RNG (like Breakthrough), so games without events keep their old random stream.
## Off in tests unless SHARDFALL_EVENTS is set; SHARDFALL_EVENTS=0 turns it off, low/normal/high set intensity.

const SupplyDrop = preload("res://scripts/supply_drop.gd")
const Surprise = preload("res://scripts/surprise.gd")

const FIRST_MIN := 180.0      # no events in the first three minutes
const GAP_MIN := 60.0         # at most one event per minute
const BASE_PER_SEC := 1.0 / 300.0
const STALE_AFTER := 240.0    # no losses this long = stalemate pressure
const STALE_MULT := 4.0
const DURATION := 120.0
const SURGE_MULT := 4.0       # crystal regrowth per second, normally 1.0
const BLIGHT_MULT := 0.0

static var force_k := -1.0    # tests only: intensity override (-1 = use the environment)
static var rng := RandomNumberGenerator.new()
static var count := 0
static var history: Array = []   # "t=123 surge" strings, oldest first
## Fields with an event running: {field, end}
static var active: Array = []
static var _acc := 0.0
static var _last_event := -INF
static var _last_lost := -1
static var _last_loss_t := 0.0


static func reset(seed: int = -1) -> void:
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED")) + 11
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	G.Registry.reset_one("supply_drop", seed)   # supply drop slice (#85 slice 2); the +12 offset is in the module
	Surprise.reset(seed + 13 if seed >= 0 else -1)     # surprise attacks (#85 amendment)
	count = 0
	history = []
	active = []
	_acc = 0.0
	_last_event = -INF
	_last_lost = -1
	_last_loss_t = 0.0


## Intensity multiplier: 0 = off. Normal play defaults to 1; test runs default to off.
static func intensity() -> float:
	if force_k >= 0.0:
		return force_k
	var env := OS.get_environment("SHARDFALL_EVENTS")
	match env:
		"0", "off":
			return 0.0
		"low":
			return 0.5
		"high":
			return 2.0
		"1", "normal":
			return 1.0
	if OS.get_environment("SHARDFALL_TEST") != "":
		return 0.0
	# Normal play: the preset sets the level (Standard = Low, #94).
	return G.Features.events_mult()


## Chance per game second of one event, before the stalemate multiplier.
static func current_rate(stale: bool) -> float:
	var r := BASE_PER_SEC * intensity()
	return r * STALE_MULT if stale else r


static func tick(delta: float) -> void:
	_restore_expired()
	G.Registry.tick("events", delta)   # supply drop module
	if intensity() <= 0.0 or not G.Features.on("events"):
		return
	var total: int = G.lost[0] + G.lost[1]
	if total != _last_lost:
		_last_lost = total
		_last_loss_t = G.time
	_acc += delta
	if _acc < 1.0:
		return
	_acc -= 1.0
	if G.time < FIRST_MIN or G.time - _last_event < GAP_MIN:
		return
	var stale: bool = G.time - _last_loss_t >= STALE_AFTER
	if rng.randf() < current_rate(stale):
		_fire()


static func _fire() -> void:
	var fields: Array = []
	for c in G.get_tree().get_nodes_in_group("crystals"):
		if not c.is_wreck and c.amount >= 50.0:
			fields.append(c)
	if fields.is_empty():
		return
	var f = fields[rng.randi() % fields.size()]
	var surge := rng.randf() < 0.5
	f.regrow_mult = SURGE_MULT if surge else BLIGHT_MULT
	active.append({"field": f, "end": G.time + DURATION})
	_last_event = G.time
	count += 1
	var kind := "surge" if surge else "blight"
	history.append("t=%d %s" % [int(G.time), kind])
	G.Recap.note("event", "both", "crystal " + kind + " in one shard field")
	if G.hud != null:
		if surge:
			G.hud.message("Crystal surge: one shard field is regrowing fast for 2 minutes.", Color(0.5, 1.0, 0.9))
		else:
			G.hud.message("Crystal blight: one shard field has stopped regrowing for 2 minutes.", Color(1.0, 0.7, 0.4))


static func _restore_expired() -> void:
	for e in active.duplicate():
		if not is_instance_valid(e["field"]):
			active.erase(e)
		elif G.time >= e["end"]:
			e["field"].regrow_mult = 1.0
			active.erase(e)
