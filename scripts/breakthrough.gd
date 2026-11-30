# Shardfall - GPL-3.0-or-later
extends RefCounted
## Technology breakthroughs (Job change #52): now and then ONE side gets a unit early, for a few minutes.
## Some units are "tech-locked" until a game time (TECH_MIN). A breakthrough opens one locked kind for one side
## for a window, a bit cheaper and faster, capped at MAX_BUILT units. Units already built stay when it ends.
## The other side only hears a vague warning, and only if it has eyes (sensor/scout) or has seen the unit.
## Pure dice (own RNG); never the same side three times in a row. Off in tests unless `force` or SHARDFALL_BREAKTHROUGH=1.

## Game seconds before each kind is normally available. Spy/superweapon never appear here.
const TECH_MIN := {"lure": 240.0, "sensor": 300.0, "airscout": 360.0, "sniper": 420.0, "bomber": 480.0, "mortar": 540.0}
const FIRST_MIN := 360.0
const FIRST_MAX := 540.0
const GAP_MIN := 480.0
const GAP_MAX := 1080.0
const LEN_MIN := 180.0
const LEN_MAX := 300.0
const DISCOUNT_MIN := 0.75   # cost and build time multiplier during the window
const DISCOUNT_MAX := 0.85
const MAX_BUILT := 4

static var force := false
static var rng := RandomNumberGenerator.new()
static var next_start := INF
static var count := 0
static var history: Array = []   # sides that got the last breakthroughs, newest last
## One slot per team: {} or {kind, end, mult, built, told}
static var slot: Array = [{}, {}]


static func reset(seed: int = -1) -> void:
	count = 0
	history = []
	slot = [{}, {}]
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED")) + 7
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	next_start = rng.randf_range(FIRST_MIN, FIRST_MAX) if enabled() else INF


static func enabled() -> bool:
	if not G.Features.on("breakthrough"):
		return false
	if force:
		return true
	var env := OS.get_environment("SHARDFALL_BREAKTHROUGH")
	if env == "0":
		return false
	return env == "1" or OS.get_environment("SHARDFALL_TEST") == ""


static func active(team: int) -> bool:
	return not slot[team].is_empty()


static func active_kind(team: int) -> String:
	return slot[team].get("kind", "")


## True when `kind` is tech-locked for `team` right now (before any breakthrough is considered).
static func _time_locked(kind: String) -> bool:
	return enabled() and TECH_MIN.has(kind) and G.time < float(TECH_MIN[kind])


## Used by G.can_train: false = this side may not train `kind` yet.
static func locked(team: int, kind: String) -> bool:
	if not _time_locked(kind):
		return false
	var s: Dictionary = slot[team]
	return not (s.get("kind", "") == kind and int(s["built"]) < MAX_BUILT)


static func note_queued(team: int, kind: String, delta: int) -> void:
	if active(team) and slot[team]["kind"] == kind and _time_locked(kind):
		slot[team]["built"] = maxi(0, int(slot[team]["built"]) + delta)


## Cost / build-time multiplier for `kind` (1.0 outside a window).
static func mult(team: int, kind: String) -> float:
	if active(team) and slot[team]["kind"] == kind and _time_locked(kind):
		return float(slot[team]["mult"])
	return 1.0


static func remaining(team: int) -> float:
	return maxf(0.0, float(slot[team].get("end", 0.0)) - G.time) if active(team) else 0.0


static func tick(_delta: float) -> void:
	if not enabled():
		return
	for t in 2:
		if active(t) and G.time >= float(slot[t]["end"]):
			_end(t)
	if G.time >= next_start:
		start(-1, "", -1.0)
	_vague_warning()


## Starts a breakthrough. team/kind/length < 0 or "" = roll them. Returns false if nothing could start.
static func start(team: int, kind: String, length: float) -> bool:
	if team < 0:
		team = rng.randi_range(0, 1)
		# never the same side three times in a row
		var n := history.size()
		if n >= 2 and history[n - 1] == history[n - 2] and history[n - 1] == team:
			team = 1 - team
	if active(team):
		next_start = G.time + 60.0
		return false
	if kind == "":
		kind = _roll_kind()
	if kind == "" or not TECH_MIN.has(kind):
		next_start = G.time + 60.0   # nothing locked right now, try again soon
		return false
	if length < 0.0:
		length = rng.randf_range(LEN_MIN, LEN_MAX)
	slot[team] = {"kind": kind, "end": G.time + length, "mult": rng.randf_range(DISCOUNT_MIN, DISCOUNT_MAX), "built": 0,
		"told": false, "seen": false}
	history.append(team)
	count += 1
	next_start = G.time + length + rng.randf_range(GAP_MIN, GAP_MAX)
	if team == G.PLAYER:
		_say("Breakthrough: %s is available early for %d minutes." % [G.UNITS[kind]["name"], int(round(length / 60.0))], Color(0.5, 0.9, 1.0))
	return true


## Dice from the kinds still locked (by time and by the feature switch); cheap and mid units weigh more.
static func _roll_kind() -> String:
	var pool: Array = []
	var weights: Array = []
	var total := 0.0
	for k in TECH_MIN:
		if G.time < float(TECH_MIN[k]) and G.Features.kind_on(k):
			var w: float = 1000.0 / float(G.UNITS[k]["cost"])
			pool.append(k)
			weights.append(w)
			total += w
	if pool.is_empty():
		return ""
	var r := rng.randf() * total
	for i in pool.size():
		r -= weights[i]
		if r <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]


static func _end(team: int) -> void:
	var k: String = slot[team]["kind"]
	slot[team] = {}
	if team == G.PLAYER:
		_say("Breakthrough over: %s is locked again until its normal tech time." % G.UNITS[k]["name"], Color(0.8, 0.8, 0.6))


## The other side hears "unusual activity" once: if it owns a sensor/scout, or it sees one of the new units.
static func _vague_warning() -> void:
	for t in 2:
		if not active(t) or bool(slot[t]["told"]) or t != G.ENEMY:
			continue   # only the player is told (the AI needs no message)
		var kind: String = slot[t]["kind"]
		var eyes := false
		for u in G.units:
			if not u.alive:
				continue
			if u.team == G.PLAYER and u.kind in ["sensor", "scout", "airscout"]:
				eyes = true
			elif u.team == t and u.kind == kind and G.side_sees(G.PLAYER, u.position, u.radius):
				eyes = true
				break
		if eyes:
			slot[t]["told"] = true
			_say("Enemy intelligence reports unusual activity.", Color(1.0, 0.8, 0.4))


static func _say(text: String, c: Color) -> void:
	if G.sfx != null:
		G.sfx.play("chime", null, -8.0)
	if G.hud != null:
		G.hud.message(text, c)
