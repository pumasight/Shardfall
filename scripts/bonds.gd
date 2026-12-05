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

static var vals := {}           # "team:a:b" (a < b officer numbers) -> float
static var _acc := 0.0


static func reset() -> void:
	vals = {}
	_acc = 0.0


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
