# Shardfall - GPL-3.0-or-later
## Officer records (Job change #36, part 2): traits, confidence, trust, work record, and the
## praise / encourage / reprimand rules. Pure data and rules: no team checks, no RNG draws
## (traits come from the officer's number, so the gameplay random stream is not disturbed).
## Squads call these; the UI only forwards the player's button presses.
extends RefCounted

const TRAITS := {
	"Bold": "Takes risks and advances",
	"Careful": "Digs in and retreats early",
	"Stubborn": "Holds a position even when told to fall back",
	"Loyal": "Follows orders even when hurt",
	"Proud": "Hates public rebuke",
	"Anxious": "Needs reassurance and calls for help often",
	"Cunning": "Flanks and uses cover best",
	"Reckless": "Chases kills",
	"Steady": "Consistent, rarely surprised",
	"Ambitious": "Wants glory and resents being passed over",
}
const TRAIT_ORDER := ["Bold", "Careful", "Stubborn", "Loyal", "Proud", "Anxious", "Cunning", "Reckless", "Steady", "Ambitious"]

const COOLDOWN := 20.0        # seconds between two feedback actions on the same officer
const REBUKE_WINDOW := 300.0  # this many rebukes inside the window = the officer asks for a transfer
const REBUKE_LIMIT := 3
const DISCIPLINE_TIME := 180.0  # a sharpened (reprimanded Bold/Ambitious) officer stays sharp this long

# Tunable numbers (0-100 scales). Good praise is a fair reward, undeserved praise a small cost.
const PRAISE_CONF := 8.0
const PRAISE_TRUST := 6.0
const UNDESERVED_TRUST := -3.0
const ENCOURAGE_CONF := 10.0
const REPRIMAND_TRUST := -5.0
const RESENT_TRUST := -8.0


## The officer record for the n-th squad of a team. Traits are fixed by n (two different traits, always).
static func make(n: int) -> Dictionary:
	var t1: String = TRAIT_ORDER[n % TRAIT_ORDER.size()]
	var t2: String = TRAIT_ORDER[(n * 3 + 5) % TRAIT_ORDER.size()]   # 2n+5 is odd, so t2 never equals t1
	return {
		"traits": [t1, t2],
		"confidence": 50.0,      # initiative and decisiveness
		"trust": 50.0,           # how exactly he follows the commander's orders
		"held": 0, "lost": 0, "kills": 0,   # work record (fed by squad events later)
		"cool": 0.0,             # seconds until the next feedback action is accepted
		"rebuke_t": [],          # game times of recent rebukes (transfer request rule)
		"sharp_until": -1.0,     # disciplined by a reprimand until this game time
		"resent": false,         # an undeserved or public reprimand: slower to obey
		"complacent": false,     # undeserved praise: a small chance of sloppiness later
		"transfer_request": false,
	}


static func has(o: Dictionary, tname: String) -> bool:
	return tname in o["traits"]


## Called every frame / tick by whoever owns the record: counts the cooldown down.
static func tick(o: Dictionary, delta: float) -> void:
	o["cool"] = maxf(0.0, float(o["cool"]) - delta)


## Praise after a good (or poor) piece of work. Stubborn officers shrug good praise off a little.
static func praise(o: Dictionary, good_work: bool) -> Dictionary:
	if float(o["cool"]) > 0.0:
		return {"ok": false, "reply": "Not now, sir."}
	o["cool"] = COOLDOWN
	if good_work:
		var k := 0.5 if has(o, "Stubborn") else 1.0
		var bonus := 1.5 if has(o, "Ambitious") or has(o, "Proud") else 1.0
		o["confidence"] = clampf(float(o["confidence"]) + PRAISE_CONF * k * bonus, 0.0, 100.0)
		o["trust"] = clampf(float(o["trust"]) + PRAISE_TRUST * k * bonus, 0.0, 100.0)
		return {"ok": true, "reply": "Thank you, sir. We will earn it again."}
	# Undeserved praise: he notices, trusts you a little less, and may get careless.
	o["trust"] = clampf(float(o["trust"]) + UNDESERVED_TRUST, 0.0, 100.0)
	o["complacent"] = true
	return {"ok": true, "reply": "Sir, that was not earned."}


## Encouragement after a setback. Returns the squad morale lift the caller should apply (see #33).
static func encourage(o: Dictionary) -> Dictionary:
	if float(o["cool"]) > 0.0:
		return {"ok": false, "reply": "Not now, sir.", "morale": 0.0}
	o["cool"] = COOLDOWN
	if has(o, "Reckless"):
		return {"ok": true, "reply": "We don't need it, sir. Give us the next one.", "morale": 0.0}
	var k := 1.5 if has(o, "Anxious") else 1.0
	o["confidence"] = clampf(float(o["confidence"]) + ENCOURAGE_CONF * k, 0.0, 100.0)
	o["complacent"] = false
	var morale := 5.0 if has(o, "Loyal") or has(o, "Steady") else 3.0
	return {"ok": true, "reply": "Understood, sir. We hold.", "morale": morale}


## Reprimand. `deserved` = the work really was poor. `public` = in front of the squad.
static func reprimand(o: Dictionary, deserved: bool, in_public: bool, t: float) -> Dictionary:
	if float(o["cool"]) > 0.0:
		return {"ok": false, "reply": "Not now, sir."}
	o["cool"] = COOLDOWN
	o["trust"] = clampf(float(o["trust"]) + REPRIMAND_TRUST, 0.0, 100.0)
	var rebukes: Array = o["rebuke_t"]
	rebukes = rebukes.filter(func(x): return t - float(x) <= REBUKE_WINDOW)
	rebukes.append(t)
	o["rebuke_t"] = rebukes
	if rebukes.size() >= REBUKE_LIMIT:
		o["transfer_request"] = true
	var reply := "Yes, sir."
	if has(o, "Bold") or has(o, "Ambitious"):
		o["sharp_until"] = t + DISCIPLINE_TIME
		reply = "Understood, sir. I will do better."
	if (has(o, "Proud") or has(o, "Loyal")) and (not deserved or in_public):
		o["trust"] = clampf(float(o["trust"]) + RESENT_TRUST, 0.0, 100.0)
		o["resent"] = true
		reply = "With respect, sir, that was not fair."
	elif has(o, "Stubborn"):
		o["resent"] = true
		reply = "We will hold it anyway, sir."
	elif has(o, "Anxious"):
		o["confidence"] = clampf(float(o["confidence"]) - 10.0, 0.0, 100.0)
		reply = "Sir... yes, sir."
	if o["transfer_request"]:
		reply = "Sir, I request a transfer."
	return {"ok": true, "reply": reply}


## Leadership 0-100 (one place, used by the squad AI). rank_level: 0 Recruit .. 3 Commander (#34).
static func leadership(o: Dictionary, rank_level: int = 0) -> float:
	var v := 20.0 + 15.0 * rank_level
	v += 0.25 * float(o["confidence"]) + 0.25 * float(o["trust"])
	v += clampf(2.0 * (int(o["kills"]) - int(o["lost"])), -10.0, 10.0)
	if has(o, "Steady"):
		v += 3.0
	if has(o, "Careful"):
		v += 2.0
	return clampf(v, 0.0, 100.0)


## Good work = held ground or kills outweigh losses (the work record, fed by squad.gd).
static func good_work(o: Dictionary) -> bool:
	return int(o["held"]) + int(o["kills"]) > int(o["lost"])


## Word for a leadership value (the officer card and F3 use the same words).
static func label(v: float) -> String:
	if v < 30.0:
		return "Poor"
	if v < 55.0:
		return "Fair"
	if v < 80.0:
		return "Good"
	return "Excellent"


## One-line card text, e.g. "Bold, Stubborn. Confident, trusts you a little."
static func card_line(o: Dictionary) -> String:
	var c := "Confident" if float(o["confidence"]) >= 60.0 else ("Shaky" if float(o["confidence"]) < 35.0 else "Steady in mind")
	var tr := "trusts you" if float(o["trust"]) >= 60.0 else ("does not trust you" if float(o["trust"]) < 35.0 else "is unsure of you")
	return "%s, %s. %s, %s." % [o["traits"][0], o["traits"][1], c, tr]
