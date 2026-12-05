# Shardfall - GPL-3.0-or-later
extends RefCounted
## Truces (Job change #51): short, random spells of peace between the two sides.
## While `active`, nobody auto-targets or fires (G.find_enemy returns null, units/buildings hold fire).
## Building, harvesting, moving and scouting go on; hidden things (IEDs) and forest Unknowns ignore it.
## It ends at a random moment (sometimes with a 2 s warning, sometimes none). A direct player attack order or
## the F7 key breaks it at once; the AI breaks it now and then (treachery). Own RNG so gameplay dice are not disturbed.

const FIRST_MIN := 240.0     # first truce no earlier than this (game seconds)
const FIRST_MAX := 480.0
const GAP_MIN := 360.0       # quiet time between truces
const GAP_MAX := 900.0
const LEN_MIN := 30.0
const LEN_MAX := 120.0
const LONG_CHANCE := 0.2     # now and then a truce lasts 1.6x longer than rolled
const WARN_CHANCE := 0.6     # chance the end is announced 2 s ahead
const AI_BREAK_AFTER := 25.0 # the AI may betray the truce once it is this old
const AI_BREAK_PER_S := 0.012

static var active := false
static var force := false          # tests: ignore the "no truces in tests" default
static var rng := RandomNumberGenerator.new()
static var next_start := INF
static var end_at := 0.0
static var warn_at := INF
static var start_t := 0.0
static var count := 0
static var breaker := -1           # team that broke the last truce, -1 = it ran out


## Called from G.reset(). `seed` < 0 = random.
static func reset(seed: int = -1) -> void:
	active = false
	count = 0
	breaker = -1
	warn_at = INF
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED"))
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	next_start = rng.randf_range(FIRST_MIN, FIRST_MAX) if enabled() else INF


static func enabled() -> bool:
	if not G.Features.on("truce"):
		return false
	if force:
		return true
	var env := OS.get_environment("SHARDFALL_TRUCE")
	if env == "0":
		return false
	return env == "1" or OS.get_environment("SHARDFALL_TEST") == ""


static func tick(_delta: float) -> void:
	if not enabled():
		return
	if not active:
		if G.time >= next_start:
			start(-1.0)
		return
	if G.time >= warn_at:
		warn_at = INF
		_say("The truce is breaking...", Color(1.0, 0.8, 0.4))
	if G.time >= end_at:
		stop(-1, "The truce is over. Fighting resumes.")


## Starts a truce now. length < 0 = roll one.
static func start(length: float) -> void:
	if active:
		return
	if length < 0.0:
		length = rng.randf_range(LEN_MIN, LEN_MAX)
		if rng.randf() < LONG_CHANCE:
			length *= 1.6
	active = true
	count += 1
	start_t = G.time
	end_at = G.time + length
	warn_at = end_at - 2.0 if rng.randf() < WARN_CHANCE else INF
	# Everybody drops what they were shooting at.
	for u in G.units:
		if is_instance_valid(u) and u.alive:
			u.target = null
			if u.order == "attack":
				u.order = "idle"
	for b in G.buildings:
		if is_instance_valid(b):
			b.target = null
	_say("A truce has begun.", Color(0.6, 1.0, 0.7))
	G.Recap.note("truce", "both", "truce begins")


## Ends the truce. by = team that broke it (-1 = ran out).
static func stop(by: int, text: String) -> void:
	if not active:
		return
	active = false
	breaker = by
	if by < 0:
		G.Conscience.record(G.PLAYER, "truce_kept")
		G.Conscience.record(G.ENEMY, "truce_kept")
	else:
		G.Conscience.record(by, "truce_break")
	warn_at = INF
	next_start = G.time + rng.randf_range(GAP_MIN, GAP_MAX)
	_say(text, Color(1.0, 0.5, 0.4))
	G.Recap.note("truce", "both", "truce over: " + text)


## Job change #65 truce rules (feature "truce_rules", default on). During a truce no attack order is taken,
## and a combat unit may not enter the other side's half (past the mid-line) or come near its HQ. Such a move
## breaks the truce at once. The rule is the same for every team; the AI checks it before it gives an order.
const NO_GO_HQ := 12.0   # metres around the enemy HQ that count as the no-go zone
const NON_COMBAT := ["harvester", "medic", "scout", "airscout", "spy", "lure", "sensor"]


static func rules_on() -> bool:
	return active and G.Features.on("truce_rules")


## True if point p is in the no-go zone for `team`: the other side's half of the map or next to its HQ.
static func in_no_go(team: int, p: Vector3) -> bool:
	var foe := G.ENEMY if team == G.PLAYER else G.PLAYER
	var own = G.nearest_building(team, "hq", Vector3.ZERO)
	var far = G.nearest_building(foe, "hq", Vector3.ZERO)
	if own == null or far == null:
		return false
	if p.distance_to(far.position) <= NO_GO_HQ:
		return true
	var mid: Vector3 = (own.position + far.position) * 0.5
	return (p - mid).dot(far.position - own.position) > 0.0


## True if a move order would put a combat unit into the no-go zone during a truce.
static func move_breaks(team: int, units: Array, dest: Vector3) -> bool:
	if not rules_on() or not in_no_go(team, dest):
		return false
	for u in units:
		if u.kind not in NON_COMBAT:
			return true
	return false


## The AI's own check before it gives an order: no attacks and no zone crossings during a truce.
static func ai_allows(team: int, cmd: Dictionary) -> bool:
	if not rules_on():
		return true
	match cmd.get("type", ""):
		"attack":
			return false
		"move", "amove":
			return not move_breaks(team, cmd.get("units", []), cmd.get("pos", Vector3.ZERO))
	return true


## Refused attack order during a truce: say why (the player can still press F7).
static func refuse() -> void:
	if G.hud != null:
		G.hud.alert("No attacks during a truce. F7 breaks it.", Color(1.0, 0.8, 0.4))


## The player's explicit "Break truce" (F7) or an attack order.
static func break_by(team: int) -> void:
	if active:
		stop(team, "You broke the truce." if team == G.PLAYER else "The enemy broke the truce!")


## One dice roll per AI think (1 s): a sneaky AI ends the truce when it is old enough.
static func ai_roll() -> void:
	if active and G.time - start_t > AI_BREAK_AFTER and rng.randf() < AI_BREAK_PER_S:
		break_by(G.ENEMY)


static func _say(text: String, c: Color) -> void:
	if G.sfx != null:
		G.sfx.play("bell", null, -8.0)
	if G.hud != null:
		G.hud.alert(text, c)
