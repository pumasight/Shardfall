# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #91: allegations about prisoner treatment (abstract: messages and numbers only, no depiction).
## A side that holds prisoners may be ACCUSED by the other side. A claim can be true (the holder really had a
## "treatment incident" under the Poor policy) or false (propaganda). Each side knows its own truth; the game
## says "claim" and the truth only goes into the recap file at game end.
## Effects are small, capped and fade over DECAY seconds: a morale knock for the accused (and a lift for the
## accuser) and less willingness of the accused side's enemies to surrender to it. Never credits (except the
## response price) and never kills units.
## Responses (player may choose with the `respond` key, otherwise automatic after RESPOND_AFTER seconds):
## denial, inspection, improve treatment, ignore. The AI runs the same code (team-neutral).
## Own seeded RNG (seed + 15): games without claims keep their old random streams.
## Off in tests and AI-vs-AI games unless asked: SHARDFALL_ALLEGATIONS=0/1, SHARDFALL_AIVAI_ALLEGATIONS=1.

const Prisoners = preload("res://scripts/prisoners.gd")
const Keymap = preload("res://scripts/keymap.gd")

const STEP := 10.0             # seconds between checks
const FIRST := 120.0           # no claims in the first two minutes
const GAP := 150.0             # at most one claim per accused side per this many seconds
const DECAY := 180.0           # effects fade to nothing over this long
const RATE_POLICY := {"poor": 0.10, "fair": 0.03, "good": 0.015}   # chance per check while prisoners are held
const RATE_TRUE_EXTRA := 0.15  # extra chance per check while an incident is unreported
const INCIDENT_CHANCE := 0.08  # Poor policy: chance per 20 s of a real incident while prisoners are held
const INCIDENT_STEP := 20.0
const CALM_FACTOR := 0.5       # after "improve treatment" repeat claims are half as likely for CALM_FOR seconds
const CALM_FOR := 240.0
const SPREAD_MIN := 10.0       # news delay: seconds before the claim is heard (only with the news_delay switch)
const SPREAD_MAX := 40.0
const FIZZLE := 0.15           # share of claims nobody believes (no effect, a small line only)
const MORALE_HIT := 4.0
const MORALE_LIFT := 2.0
const SURRENDER_CUT := 0.3     # at full strength the accused side's prisoners-for-surrender scale drops by this
const RESPOND_AFTER := 20.0
const RESPONSES := ["ignore", "denial", "inspect", "improve"]
## price in credits, and the multiplier on the claim strength when it works as intended
const RESPONSE_COST := {"ignore": 0, "denial": 20, "inspect": 80, "improve": 0}

static var force_mode := -1          # tests only: 0 off, 1 on
static var rng := RandomNumberGenerator.new()
static var propaganda := [1.0, 1.0]  # hidden per side, scales how often it makes claims
static var incidents := [0, 0]       # real treatment incidents not yet claimed, per holding side
static var claims: Array = []        # active effects: {accused, strength, start}
static var pending: Array = []       # claims waiting for a response: {accused, truth, at, respond_at, choice, start}
static var history: Array = []       # "t=300 team1 claim true" strings (truth for the lab and tests)
static var count_true := 0
static var count_false := 0
static var _acc := 0.0
static var _inc_acc := 0.0
static var _last_claim := [-INF, -INF]
static var _calm_until := [-INF, -INF]
static var _delayed: Array = []      # claims in the news delay: {accused, truth, at}


static func reset(seed: int = -1) -> void:
	if seed < 0 and OS.get_environment("SHARDFALL_SEED") != "":
		seed = int(OS.get_environment("SHARDFALL_SEED")) + 15
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	propaganda = [rng.randf_range(0.7, 1.3), rng.randf_range(0.7, 1.3)]
	incidents = [0, 0]
	claims = []
	pending = []
	_delayed = []
	history = []
	count_true = 0
	count_false = 0
	_acc = 0.0
	_inc_acc = 0.0
	_last_claim = [-INF, -INF]
	_calm_until = [-INF, -INF]


static func enabled() -> bool:
	if force_mode >= 0:
		return force_mode == 1
	var env := OS.get_environment("SHARDFALL_ALLEGATIONS")
	if env != "":
		return env == "1"
	if OS.get_environment("SHARDFALL_TEST") == "aivai":
		return OS.get_environment("SHARDFALL_AIVAI_ALLEGATIONS") == "1" and G.Features.on("prisoners")
	if OS.get_environment("SHARDFALL_TEST") != "":
		return false
	return G.Features.on("allegations") and G.Features.on("prisoners")


## Current strength 0..1 of the claims against `team` (they fade linearly).
static func strength(team: int) -> float:
	var s := 0.0
	for c in claims:
		if c["accused"] == team:
			s = maxf(s, float(c["strength"]) * clampf(1.0 - (G.time - float(c["start"])) / DECAY, 0.0, 1.0))
	return s


## Multiplier on how willing enemy squads are to surrender to `holder` (1.0 = unchanged).
static func surrender_factor(holder: int) -> float:
	return 1.0 - SURRENDER_CUT * strength(holder)


static func chance_per_check(accused: int) -> float:
	var r: float = RATE_POLICY[Prisoners.policy[accused]]
	if incidents[accused] > 0:
		r += RATE_TRUE_EXTRA
	if G.time < _calm_until[accused]:
		r *= CALM_FACTOR
	return r * float(propaganda[1 - accused])


static func tick(delta: float) -> void:
	if not enabled():
		return
	claims = claims.filter(func(c): return G.time - float(c["start"]) < DECAY)
	_resolve_pending()
	for d in _delayed.duplicate():
		if G.time >= float(d["at"]):
			_delayed.erase(d)
			_announce(int(d["accused"]), bool(d["truth"]), bool(d["fizzle"]))
	_inc_acc += delta
	_acc += delta
	if _inc_acc >= INCIDENT_STEP:
		_inc_acc -= INCIDENT_STEP
		for t in 2:
			var roll := rng.randf()   # drawn always: stream length does not depend on state
			if Prisoners.held[t] > 0 and Prisoners.policy[t] == "poor" and roll < INCIDENT_CHANCE:
				incidents[t] += 1
	if _acc < STEP:
		return
	_acc -= STEP
	if G.time < FIRST:
		return
	for accused in 2:
		var roll := rng.randf()
		var truth_roll := rng.randf()
		if Prisoners.held[accused] <= 0 or G.time - float(_last_claim[accused]) < GAP:
			continue
		if roll >= chance_per_check(accused):
			continue
		_last_claim[accused] = G.time
		var truth: bool = incidents[accused] > 0
		if truth:
			incidents[accused] -= 1
		var delay := 0.0
		if G.Features.on("news_delay"):
			delay = rng.randf_range(SPREAD_MIN, SPREAD_MAX)
		_delayed.append({"accused": accused, "truth": truth, "fizzle": truth_roll < FIZZLE and not truth, "at": G.time + delay})


static func _announce(accused: int, truth: bool, fizzle: bool) -> void:
	var accuser := 1 - accused
	history.append("t=%d team%d claim %s%s" % [int(G.time), accused, "true" if truth else "false", " fizzled" if fizzle else ""])
	if truth:
		count_true += 1
	else:
		count_false += 1
	var who := "you" if accused == G.PLAYER else "enemy"
	G.Recap.note("allegation", who, "claim of prisoner mistreatment against %s: %s%s" % [
		"you" if accused == G.PLAYER else "the enemy", "TRUE" if truth else "false (propaganda)", ", nobody believed it" if fizzle else ""])
	if fizzle:
		if accused == G.PLAYER and G.hud != null:
			G.hud.message("Claim: the enemy says your prisoners are mistreated. Nobody seems to believe it.", Color(0.8, 0.8, 0.6))
		return
	claims.append({"accused": accused, "strength": 1.0, "start": G.time})
	G.Morale.add(accused, -MORALE_HIT, "allegation against us")
	G.Morale.add(accuser, MORALE_LIFT, "allegation against the enemy")
	pending.append({"accused": accused, "truth": truth, "start": G.time, "respond_at": G.time + RESPOND_AFTER, "choice": ""})
	if G.hud != null:
		if accused == G.PLAYER:
			G.hud.alert("Claim: the enemy says your prisoners are mistreated. Auto reply in %d s (%s: change it)." % [
				int(RESPOND_AFTER), Keymap.key_name(Keymap.bound_key("respond"))], Color(1.0, 0.8, 0.5))
		else:
			G.hud.message("Claim: your side says enemy prisoners are mistreated (unconfirmed).", Color(0.8, 0.9, 1.0))


static func _resolve_pending() -> void:
	for p in pending.duplicate():
		if G.time < float(p["respond_at"]):
			continue
		pending.erase(p)
		var accused := int(p["accused"])
		var choice: String = p["choice"] if p["choice"] != "" else auto_choice(accused, bool(p["truth"]))
		respond(accused, choice, p)


## What the side does by itself: fix real mistreatment, deny a false claim, never spend what it does not have.
static func auto_choice(accused: int, truth: bool) -> String:
	if truth and Prisoners.policy[accused] != "good":
		return "improve"
	if G.money[accused] >= int(RESPONSE_COST["denial"]):
		return "denial"
	return "ignore"


## Applies a response to the newest active claim against `accused`. Returns false when it could not be paid.
static func respond(accused: int, choice: String, p: Dictionary = {}) -> bool:
	if not RESPONSES.has(choice):
		return false
	var cost := int(RESPONSE_COST[choice])
	if cost > G.money[accused]:
		choice = "ignore"
		cost = 0
	G.money[accused] = maxi(0, G.money[accused] - cost)
	var truth: bool = bool(p.get("truth", false))
	var mult := 1.0
	if p.has("truth"):   # Job change #92: honesty and care go in the conscience ledger
		if choice == "denial" and truth:
			G.Conscience.record(accused, "deny_true")
		elif choice == "inspect" and not truth:
			G.Conscience.record(accused, "correct_false")
		elif choice == "improve" and truth:
			G.Conscience.record(accused, "improve_true")
	match choice:
		"denial":
			# Works better when the side really treated prisoners fairly or well.
			mult = 0.5 if (not truth and Prisoners.policy[accused] != "poor") else 0.85
		"inspect":
			if truth:
				mult = 1.0
				G.Morale.add(accused, -MORALE_HIT * 0.5, "inspection confirmed the claim")
			else:
				mult = 0.2
		"improve":
			var order := ["poor", "fair", "good"]
			Prisoners.set_policy(accused, order[mini(order.find(Prisoners.policy[accused]) + 1, 2)])
			incidents[accused] = 0
			_calm_until[accused] = G.time + CALM_FOR
			mult = 0.8
	if mult < 1.0:
		for c in claims:
			if c["accused"] == accused:
				c["strength"] = float(c["strength"]) * mult
		G.Morale.add(accused, MORALE_HIT * (1.0 - mult) * 0.5, "claim answered")
	history.append("t=%d team%d response %s" % [int(G.time), accused, choice])
	if accused == G.PLAYER and G.hud != null:
		G.hud.message("Reply to the claim: %s%s." % [choice, " (%d credits)" % cost if cost > 0 else ""], Color(0.9, 0.85, 0.6))
	return true


## The player's key: cycles the reply that will be sent when the timer ends. Returns the new choice, "" if no claim waits.
static func cycle_choice(team: int) -> String:
	for p in pending:
		if p["accused"] == team:
			var i: int = RESPONSES.find(p["choice"]) if p["choice"] != "" else -1
			p["choice"] = RESPONSES[(i + 1) % RESPONSES.size()]
			return p["choice"]
	return ""


static func choice_note(choice: String) -> String:
	match choice:
		"denial":
			return "Denial (20 credits): weak, works best if you really treated prisoners well"
		"inspect":
			return "Open the compound (80 credits): clears a false claim, confirms a true one"
		"improve":
			return "Improve treatment: one step kinder, costs upkeep, fewer repeat claims"
	return "Ignore: the claim fades by itself"
