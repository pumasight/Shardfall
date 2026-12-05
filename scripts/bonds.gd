# Shardfall - GPL-3.0-or-later
## Officer bonds (Job change #93c slices 8-9): one value per pair of officers of a team, -3 Rivals .. +3 Close.
## Start value comes from leaning and traits (fixed by officer number, no RNG). Shared agreement with the
## leader's decisions pulls two officers together, opposite verdicts push them apart, and everything
## decays toward Neutral. Pure data; the same code runs for both teams.
extends RefCounted

const STEP := 0.5               # bond change when two officers judge a decision the same way / opposite ways
const DECAY_PER_SEC := 1.0 / 300.0   # about one step per 5 minutes
const CLOSE_AT := 1.5
const RIVAL_AT := -1.5
const PRAISE_SOUR := -0.4       # undeserved praise to one officer sours rivals' view of the pair

const BURDEN_TRUST := 1.0       # per Close partner who is not troubled by the same decision
const BURDEN_CONF := 1.0
const BURDEN_MAX := 2

const NEAR := 40.0              # metres: squads this close count as "adjacent" for the effects below
const NEAR_MORALE := 1.5        # morale for a squad per Close neighbour (rival: minus the same), capped at +-3
const RIVAL_COHESION := -3.0    # leadership per Rival neighbour in the same area, capped at -6
const RIVAL_DELAY := 4.0        # seconds a Rival waits before backing a support request
const CLOSE_COOLDOWN := 0.6     # a Close neighbour makes the support request come back this much sooner
const TOGETHER_COOLDOWN := 300.0  # per pair, "Bring together"
const TOGETHER_GAIN := 1.0

static var vals := {}           # "team:a:b" (a < b officer numbers) -> float
static var together := {}       # pair key -> game time of the last "Bring together"
static var _acc := 0.0
static var _near_t := -INF      # cache of the neighbour lists, refreshed once a second of game time
static var _near := {}


static func reset() -> void:
	vals = {}
	together = {}
	_acc = 0.0
	_near_t = -INF
	_near = {}


static func _key(team: int, a: int, b: int) -> String:
	return "%d:%d:%d" % [team, mini(a, b), maxi(a, b)]


## Start value from two officer records (same leaning a little warmer, Humane vs Ruthless cooler).
static func base(ra: Dictionary, rb: Dictionary) -> float:
	var v := 0.0
	if ra["leaning"] == rb["leaning"]:
		v += 1.0
	elif (ra["leaning"] == "Humane" and rb["leaning"] == "Ruthless") or (ra["leaning"] == "Ruthless" and rb["leaning"] == "Humane"):
		v -= 1.0
	if G.OfficerScript.has(ra, "Proud") and G.OfficerScript.has(rb, "Proud"):
		v -= 1.0
	if G.OfficerScript.has(ra, "Loyal") and G.OfficerScript.has(rb, "Loyal"):
		v += 1.0
	return v


static func get_val(team: int, ra: Dictionary, rb: Dictionary) -> float:
	var k := _key(team, int(ra.get("num", 0)), int(rb.get("num", 0)))
	if not vals.has(k):
		vals[k] = base(ra, rb)
	return float(vals[k])


static func add(team: int, ra: Dictionary, rb: Dictionary, d: float) -> void:
	var k := _key(team, int(ra.get("num", 0)), int(rb.get("num", 0)))
	vals[k] = clampf(get_val(team, ra, rb) + d, -3.0, 3.0)


## Called by Conscience after every officer has judged one decision. verdicts = [[rec, +1/-1/0], ...].
static func on_judged(team: int, verdicts: Array) -> void:
	for i in verdicts.size():
		for j in range(i + 1, verdicts.size()):
			var vi: int = verdicts[i][1]
			var vj: int = verdicts[j][1]
			if vi == 0 or vj == 0:
				continue
			add(team, verdicts[i][0], verdicts[j][0], STEP if vi == vj else -STEP)
	_share_burden(team, verdicts)


## #93e: an officer troubled by a decision is steadied by each Close partner who was not (trust +1, confidence +1,
## at most two partners), so a bonded pair carries the burden together. Rivals give nothing.
static func _share_burden(team: int, verdicts: Array) -> void:
	for a in verdicts:
		if int(a[1]) >= 0:
			continue
		var helpers := 0
		for b in verdicts:
			if b == a or int(b[1]) <= 0 or helpers >= BURDEN_MAX:
				continue
			if get_val(team, a[0], b[0]) >= CLOSE_AT:
				a[0]["trust"] = clampf(float(a[0]["trust"]) + BURDEN_TRUST, 0.0, 100.0)
				a[0]["confidence"] = clampf(float(a[0]["confidence"]) + BURDEN_CONF, 0.0, 100.0)
				helpers += 1


## Praise or promotion of one officer that was not earned sours every pair that officer is in.
static func on_undeserved_praise(team: int, rec: Dictionary) -> void:
	for sq in G.squads[team]:
		if sq.rec.is_empty() or sq.rec == rec:
			continue
		add(team, rec, sq.rec, PRAISE_SOUR)


static func tick(delta: float) -> void:
	_acc += delta
	if _acc < 10.0:
		return
	var d := _acc * DECAY_PER_SEC
	_acc = 0.0
	for k in vals:
		var v: float = vals[k]
		vals[k] = maxf(0.0, v - d) if v > 0.0 else minf(0.0, v + d)


static func word(v: float) -> String:
	if v >= CLOSE_AT:
		return "Close"
	if v <= RIVAL_AT:
		return "Rival"
	return "Neutral"


## "Close to Wren Varga, Rival of Okoro" for the panel; empty when nothing stands out.
static func line(team: int, sq) -> String:
	var bits: PackedStringArray = []
	for other in G.squads[team]:
		if other == sq or other.rec.is_empty():
			continue
		var w := word(get_val(team, sq.rec, other.rec))
		if w == "Close":
			bits.append("Close to " + other.officer)
		elif w == "Rival":
			bits.append("Rival of " + other.officer)
	return "" if bits.is_empty() else "Bonds: " + ", ".join(bits)


## Officers (squads) of the team that are Close to this one.
static func close_ones(team: int, sq) -> Array:
	var out: Array = []
	for other in G.squads[team]:
		if other != sq and not other.rec.is_empty() and get_val(team, sq.rec, other.rec) >= CLOSE_AT:
			out.append(other)
	return out


## Neighbouring squads of the same team within NEAR metres: {"close": [...], "rival": [...]}. Cached for 1 s.
static func neighbours(team: int, sq) -> Dictionary:
	if G.time - _near_t >= 1.0 or G.time < _near_t:
		_near = {}
		_near_t = G.time
	if _near.has(sq):
		return _near[sq]
	var out := {"close": [], "rival": []}
	if G.OfficerScript.conscience_on() and not sq.rec.is_empty() and not sq.living().is_empty():
		var c: Vector3 = sq._centre()
		for other in G.squads[team]:
			if other == sq or other.rec.is_empty() or other.living().is_empty():
				continue
			if other._centre().distance_to(c) > NEAR:
				continue
			var w := word(get_val(team, sq.rec, other.rec))
			if w == "Close":
				out["close"].append(other)
			elif w == "Rival":
				out["rival"].append(other)
	_near[sq] = out
	return out


## Morale for a squad from its neighbours: Close = steadier, Rival = uneasy (capped, same for both teams).
static func morale_for(sq) -> float:
	if sq == null or sq.rec.is_empty():
		return 0.0
	var n := neighbours(sq.team, sq)
	return clampf(NEAR_MORALE * float(n["close"].size() - n["rival"].size()), -2.0 * NEAR_MORALE, 2.0 * NEAR_MORALE)


## Leadership lost because Rival officers share the area (shown in the panel why-line).
static func cohesion(sq) -> float:
	if sq == null or sq.rec.is_empty():
		return 0.0
	return maxf(2.0 * RIVAL_COHESION, RIVAL_COHESION * float(neighbours(sq.team, sq)["rival"].size()))


## Seconds a squad waits before backing a request from `sq` (0 unless a Rival is the nearest helper). Returns [delay, rival squad].
static func support_delay(sq) -> Array:
	var n := neighbours(sq.team, sq)
	if n["rival"].is_empty():
		return [0.0, null]
	return [RIVAL_DELAY, n["rival"][0]]


## Support cooldown scale: Close neighbours answer faster.
static func support_cooldown_scale(sq) -> float:
	return CLOSE_COOLDOWN if not neighbours(sq.team, sq)["close"].is_empty() else 1.0


## "Bring together" (panel button): the officer of `sq` and the worst bond he has (a Rival first, else the lowest below Close).
## Costs nothing, +1 bond, once per pair per TOGETHER_COOLDOWN. Returns the other squad, or null when nothing was done.
static func bring_together(sq):
	if not G.OfficerScript.conscience_on() or sq == null or sq.rec.is_empty():
		return null
	var best = null
	var best_v := CLOSE_AT
	for other in G.squads[sq.team]:
		if other == sq or other.rec.is_empty():
			continue
		var v := get_val(sq.team, sq.rec, other.rec)
		var k := _key(sq.team, int(sq.rec.get("num", 0)), int(other.rec.get("num", 0)))
		if G.time - float(together.get(k, -INF)) < TOGETHER_COOLDOWN:
			continue
		if v < best_v:
			best_v = v
			best = other
	if best == null:
		return null
	together[_key(sq.team, int(sq.rec.get("num", 0)), int(best.rec.get("num", 0)))] = G.time
	add(sq.team, sq.rec, best.rec, TOGETHER_GAIN)
	return best


## Counts for the lab: [close pairs, rival pairs] of one team (stored bonds only).
static func pair_counts(team: int) -> Array:
	var c := 0
	var r := 0
	for k in vals:
		if not String(k).begins_with("%d:" % team):
			continue
		var w := word(float(vals[k]))
		if w == "Close":
			c += 1
		elif w == "Rival":
			r += 1
	return [c, r]
