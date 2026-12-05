# Shardfall - GPL-3.0-or-later
## Defection (Job change #93c slice 5): an officer who has reached "Considering leaving" and stayed there may
## leave: (a) quit and go home (a replacement takes the squad), or (b) desert with part of the squad (those
## units leave the map). Rare: nothing in the first 3 minutes or during a truce, one per side per 6 minutes,
## and a seeded roll. The same code runs for both teams. Going over to the other side is NOT built yet.
## No departed officer ever returns (design rule): replacements get new names from a general pool.
extends RefCounted

const FIRST_AT := 180.0         # seconds of game time before anyone may leave
const COOLDOWN := 360.0         # per team
const STAY_TIME := 45.0         # seconds spent in the Considering stage before a roll counts
const CHECK_EVERY := 10.0
const CHANCE := 0.35            # per check once eligible
const DESERT_SHARE := 0.25      # of the rolls that leave, this share becomes a desertion (squad of 3+)
const MORALE_HIT := -3.0
const PARTNER_TRUST := -10.0    # a Close partner who is already troubled loses trust
const PARTNER_UNEASE := 2

static var last_t := [-INF, -INF]
static var count := [0, 0]
static var log: Array = []      # [{t, team, officer, how, why}]
static var _acc := 0.0
static var _since := {}         # squad -> game time the Considering stage began
static var _spare := [0, 0]     # replacement officer counter per team


static func reset() -> void:
	last_t = [-INF, -INF]
	count = [0, 0]
	log = []
	_acc = 0.0
	_since = {}
	_spare = [0, 0]


static func allowed(team: int) -> bool:
	return G.OfficerScript.conscience_on() and G.time >= FIRST_AT and not G.Truce.active \
		and G.time - float(last_t[team]) >= COOLDOWN


static func tick(delta: float) -> void:
	if not G.OfficerScript.conscience_on():
		return
	_acc += delta
	if _acc < CHECK_EVERY:
		return
	_acc = 0.0
	for team in 2:
		var cand = null
		for sq in G.squads[team]:
			if sq.rec.is_empty():
				continue
			if int(sq.rec.get("stage", 0)) < 3:
				_since.erase(sq)
				continue
			if not _since.has(sq):
				_since[sq] = G.time
			if cand == null and G.time - float(_since[sq]) >= STAY_TIME:
				cand = sq
		if cand != null and allowed(team) and G.grng.randf() < CHANCE:
			leave(team, cand, G.grng.randf())


## The officer of `sq` leaves. roll < DESERT_SHARE and a squad of 3+ = desertion, else quit. Returns the way.
static func leave(team: int, sq, roll: float) -> String:
	var rec: Dictionary = sq.rec
	var who: String = sq.officer if sq.officer != "" else "Squad " + sq.name
	var why := "%s, troubled by %d harsh acts" % [rec.get("leaning", "?"), _troubles(rec)]
	var how := "quit"
	var members: Array = sq.living()
	if roll < DESERT_SHARE and members.size() >= 3:
		how = "deserted"
		var n := 0
		for i in members.size():
			if i % 2 == 1:   # every other unit follows him (fixed order, no RNG)
				var u = members[i]
				sq.remove(u)
				G.units.erase(u)
				u.queue_free()
				n += 1
		why += ", took %d units" % n
	# a replacement officer with a new name and a fresh record takes the squad
	_spare[team] += 1
	var num: int = 100 + _spare[team] * 7 + team
	sq.officer = G.SquadScript.officer_name(num)
	sq.rec = G.OfficerScript.make(num)
	sq.rec["trust"] = 40.0
	sq._announced_level = 0
	G.Morale.add(team, MORALE_HIT, "an officer left")
	last_t[team] = G.time
	count[team] += 1
	_since.erase(sq)
	# a Close partner who is already uneasy is pulled toward leaving (warned stages only)
	for other in G.Bonds.close_ones(team, sq):
		if int(other.rec.get("stage", 0)) >= 1:
			other.rec["trust"] = clampf(float(other.rec["trust"]) + PARTNER_TRUST, 0.0, 100.0)
			other.rec["troubled"]["officer_left"] = int(other.rec["troubled"].get("officer_left", 0)) + PARTNER_UNEASE
	var text := "%s left: %s (%s)" % [who, why, how]
	log.append({"t": G.time, "team": team, "officer": who, "how": how, "why": why})
	G.Recap.note("officer", "you" if team == G.PLAYER else "enemy", text)
	if team == G.PLAYER and G.hud != null:
		G.hud.alert("%s has %s. A new officer, %s, takes the squad." % [who, "quit" if how == "quit" else "deserted with part of the squad", sq.officer], Color(1.0, 0.6, 0.4), sq._centre())
	return how


static func _troubles(rec: Dictionary) -> int:
	var t := 0
	for k in rec.get("troubled", {}):
		t += int(rec["troubled"][k])
	return t
