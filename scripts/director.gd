# Shardfall - GPL-3.0-or-later
extends RefCounted
## Game director (Job change #89): comeback help when a game turns into a blowout.
## Every STEP seconds both teams get ONE score (army value + harvesters + base value). If one side leads by
## more than the threshold for SUSTAIN seconds, the TRAILING side (player or AI, same rule both ways) gets one
## help, at most one per GAP seconds: reinforcements at its HQ, a credit drop, or blight on the leader's
## nearest shard field. It never removes what the leader owns and is never a free win. Always announced.
## Modes: off / mild / strong. Own seeded RNG (seed + 14), so it never shifts other random streams.
## Not built yet (noted in the journal): bad weather on the leader's route, truce offer, save/load of its state.
## Off in tests and AI-vs-AI games unless asked: SHARDFALL_DIRECTOR=off|mild|strong, SHARDFALL_AIVAI_DIRECTOR=0/1.

const STEP := 30.0          # seconds between lead readings
const SUSTAIN := 120.0      # the lead must hold this long
const GAP := 60.0           # at most one help per this many seconds
const FIRST := 240.0        # no help in the first four minutes
## Per mode: lead needed (-1..1 share of the combined score), reinforcement size, credits.
const MODES := {
	"mild": {"lead": 0.5, "units": 3, "credits": 250},
	"strong": {"lead": 0.4, "units": 5, "credits": 450},
}
const HARVESTER_VALUE := 150.0
const KINDS := ["reinforce", "credits", "blight"]
const BLIGHT_SECONDS := 120.0
const SAFE_DIST := 30.0     # reinforcements never appear within this distance of the leader's units

static var force_mode := ""        # tests only: "off" / "mild" / "strong" overrides everything
static var rng := RandomNumberGenerator.new()
static var history: Array = []     # "t=300 team1 reinforce" strings, oldest first
static var count := [0, 0]         # helps received per team
static var last_lead := 0.0        # latest lead from the player's view, -1..1
static var _acc := 0.0
static var _over := 0.0            # seconds the current blowout has lasted
static var _trailing := -1         # team that trails during the current blowout
static var _last_help := -INF


static func reset(seed: int = -1) -> void:
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED")) + 14
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	history = []
	count = [0, 0]
	last_lead = 0.0
	_acc = 0.0
	_over = 0.0
	_trailing = -1
	_last_help = -INF


## Active mode name: "off", "mild" or "strong".
static func mode() -> String:
	if force_mode != "":
		return force_mode
	var env := OS.get_environment("SHARDFALL_DIRECTOR")
	if env in ["off", "mild", "strong"]:
		return env
	if OS.get_environment("SHARDFALL_TEST") == "aivai":
		return "mild" if OS.get_environment("SHARDFALL_AIVAI_DIRECTOR") == "1" else "off"
	if OS.get_environment("SHARDFALL_TEST") != "":
		return "off"
	if not G.Features.on("director") or G.Features.difficulty() >= 2:
		return "off"
	return "strong" if G.Features.on("director_strong") else "mild"


## One number for a team: army value (armed units count fully, unarmed 0.4) + harvesters + base value.
static func team_score(team: int) -> float:
	var s := 0.0
	for u in G.units:
		if not is_instance_valid(u) or not u.alive or u.team != team:
			continue
		if u.kind == "harvester":
			s += HARVESTER_VALUE
			continue
		var cost := float(G.UNITS[u.kind].get("cost", 100))
		var w := 1.0 if float(G.UNITS[u.kind].get("range", 0.0)) > 0.0 else 0.4
		s += cost * w * (0.4 + 0.6 * clampf(u.hp / maxf(u.max_hp, 1.0), 0.0, 1.0))
	for b in G.buildings:
		if not is_instance_valid(b) or not b.alive or b.team != team or b.constructing or not G.BUILDINGS.has(b.kind):
			continue
		s += maxf(float(G.BUILDINGS[b.kind].get("cost", 0)), 300.0) * clampf(b.hp / maxf(b.max_hp, 1.0), 0.0, 1.0)
	return s


## Lead of team 0 over team 1 as a share of the combined score: +1 all mine, -1 all theirs.
static func lead_of(score0: float, score1: float) -> float:
	var t := score0 + score1
	if t <= 0.001:
		return 0.0
	return clampf((score0 - score1) / t, -1.0, 1.0)


static func tick(delta: float) -> void:
	var m := mode()
	if m == "off":
		_over = 0.0
		_trailing = -1
		return
	_acc += delta
	if _acc < STEP:
		return
	_acc -= STEP
	last_lead = lead_of(team_score(G.PLAYER), team_score(G.ENEMY))
	var need: float = MODES[m]["lead"]
	var trailing := -1
	if last_lead >= need:
		trailing = G.ENEMY
	elif last_lead <= -need:
		trailing = G.PLAYER
	if trailing < 0 or trailing != _trailing:
		_over = 0.0 if trailing < 0 else STEP
		_trailing = trailing
		return
	_over += STEP
	if _over < SUSTAIN or G.time < FIRST or G.time - _last_help < GAP:
		return
	if _help(trailing, m):
		_last_help = G.time
		_over = 0.0   # the next help needs another full SUSTAIN of blowout


static func _hq(team: int):
	for b in G.buildings:
		if is_instance_valid(b) and b.alive and b.team == team and b.kind == "hq":
			return b
	return null


## Gives `team` one help. Returns false when nothing could be done (no HQ, nowhere to land).
static func _help(team: int, m: String) -> bool:
	var hq = _hq(team)
	if hq == null:
		return false
	var kinds := KINDS.duplicate()
	var pick: String = kinds[rng.randi() % kinds.size()]
	var text := ""
	match pick:
		"reinforce":
			var n: int = _reinforce(team, hq, int(MODES[m]["units"]))
			if n > 0:
				text = "%d reinforcements at the base" % n
		"credits":
			var amount: int = MODES[m]["credits"]
			G.money[team] += amount
			text = "a supply drop of %d credits" % amount
		"blight":
			var f = _leader_field(1 - team)
			if f != null:
				f.regrow_mult = G.Events.BLIGHT_MULT
				G.Events.active.append({"field": f, "end": G.time + BLIGHT_SECONDS})
				text = "blight on the leader's nearest shard field"
	if text == "":
		return false   # the roll found nothing to do; try again next reading
	count[team] += 1
	history.append("t=%d team%d %s" % [int(G.time), team, pick])
	var who := "you" if team == G.PLAYER else "enemy"
	G.Recap.note("director", who, "comeback help: " + text)
	if G.hud != null:
		if team == G.PLAYER:
			G.hud.message("Help is on the way (comeback): %s." % text, Color(0.6, 0.9, 1.0))
		else:
			G.hud.message("The enemy is far behind and gets comeback help: %s." % text, Color(0.8, 0.8, 0.6))
	return true


static func _reinforce(team: int, hq, n: int) -> int:
	var at: Vector3 = hq.exit_point()
	for u in G.units:   # never land inside the leader's sight of its own units
		if is_instance_valid(u) and u.alive and u.team != team and u.position.distance_to(at) < SAFE_DIST:
			return 0
	var made := 0
	for i in n:
		var kind := "tank" if i % 3 == 2 and G.can_train(team, "tank") else "trooper"
		G.world.spawn_unit(kind, team, at, null)
		made += 1
	return made


## The shard field closest to the leader's HQ that still has crystals.
static func _leader_field(leader: int):
	var hq = _hq(leader)
	if hq == null or not is_instance_valid(hq):
		return null
	var best = null
	var bd := INF
	for c in G.get_tree().get_nodes_in_group("crystals"):
		if not is_instance_valid(c) or c.is_wreck or c.amount < 50.0:
			continue
		var d: float = c.position.distance_to(hq.position)
		if d < bd:
			bd = d
			best = c
	return best
