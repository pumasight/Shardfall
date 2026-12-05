# Shardfall - GPL-3.0-or-later
## Job change #34 Rank: units earn Private / Sergeant / Captain / Commander by surviving battles and
## making kills. One place for the table and the rules; unit.gd / entity.gd only call in.
## Team-neutral (same table for both sides). No RNG. Harvesters, scouts, collectors and medics do not rank.
extends RefCounted
const SquadScript = preload("res://scripts/squad.gd")

const NAMES := ["Recruit", "Private", "Sergeant", "Captain", "Commander"]
## Points needed for ranks 1..4 (a battle = 1 point, a kill = KILL_PTS / HIGH_KILL_PTS).
const NEED := [2.0, 5.0, 10.0, 20.0]
## Per rank: max HP, damage dealt, damage taken, reload time (all multipliers), morale resilience (points).
const HP_MULT := [1.0, 1.10, 1.20, 1.30, 1.30]
const DMG_MULT := [1.0, 1.05, 1.10, 1.15, 1.15]
const TAKEN_MULT := [1.0, 1.0, 0.90, 0.80, 0.80]
const RELOAD_MULT := [1.0, 1.0, 1.0, 0.93, 0.93]
const MORALE_BONUS := [0.0, 2.0, 5.0, 10.0, 10.0]
const HEAL_PER_SEC := 1.0       # Commander rank trickle
const BATTLE_GAP := 45.0        # a long brawl is ONE battle: at most one per this many seconds
const FIGHT_QUIET := 8.0        # no damage dealt/taken for this long = the fight is over
const KILL_PTS := 0.4
const HIGH_KILL_PTS := 1.0      # harvester, sensor, artillery, building
const SAME_KIND_WINDOW := 30.0  # farming one target type: credit x SAME_KIND_FACTOR inside this window
const SAME_KIND_FACTOR := 0.15
const HIGH_VALUE := ["harvester", "sensor", "mortar", "hunter", "sniper"]
const NO_RANK := ["harvester", "scout", "airscout", "medic", "collector"]

static var heroes := [{}, {}]   # per team: kind -> the living Commander (one per type per player)
static var promotions := [0, 0]
static var last_msg := ""


static func reset() -> void:
	heroes = [{}, {}]
	promotions = [0, 0]
	last_msg = ""


static func on() -> bool:
	return G.Features.on("rank")


static func eligible(u) -> bool:
	return u != null and not u.is_building and not NO_RANK.has(u.kind)


static func name_of(u) -> String:
	return NAMES[int(u.rank)]


static func dmg_mult(u) -> float:
	return DMG_MULT[int(u.rank)] if on() else 1.0


static func taken_mult(u) -> float:
	return TAKEN_MULT[int(u.rank)] if on() else 1.0


static func reload_mult(u) -> float:
	return RELOAD_MULT[int(u.rank)] if on() else 1.0


static func morale_bonus(u) -> float:
	return MORALE_BONUS[int(u.rank)] if on() else 0.0


## A fight touched this unit (it dealt or took damage).
static func engaged(u) -> void:
	if eligible(u) and on():
		u.fight_t = G.time
		u.fight_pending = true


## Called by entity.gd when `killer` destroys `victim`.
static func kill(killer, victim) -> void:
	if not eligible(killer) or not on() or not is_instance_valid(victim):
		return
	var high: bool = victim.is_building or HIGH_VALUE.has(victim.kind)
	var pts := HIGH_KILL_PTS if high else KILL_PTS
	if killer.last_kill_kind == victim.kind and G.time - killer.last_kill_t < SAME_KIND_WINDOW:
		pts *= SAME_KIND_FACTOR   # farming the same target type earns almost nothing
	killer.last_kill_kind = victim.kind
	killer.last_kill_t = G.time
	killer.rank_kills += 1
	killer.rank_pts += pts
	_check(killer)


## Every unit think tick (0.25 s): finished fights count as a battle; Commanders mend slowly.
static func think(u) -> void:
	if not on() or not eligible(u):
		return
	if u.fight_pending and G.time - u.fight_t >= FIGHT_QUIET:
		u.fight_pending = false
		if G.time - u.last_battle_t >= BATTLE_GAP:
			u.last_battle_t = G.time
			u.battles += 1
			u.rank_pts += 1.0
			_check(u)
	if u.rank >= 4 and u.hp < u.max_hp and u.hit_quiet <= 0.0:
		u.hp = minf(u.max_hp, u.hp + HEAL_PER_SEC * 0.25)


static func _check(u) -> void:
	var target := 0
	for i in NEED.size():
		if u.rank_pts >= float(NEED[i]):
			target = i + 1
	if target > 3:   # Commander: only one per type per player
		var h = heroes[u.team].get(u.kind)
		if h != null and is_instance_valid(h) and h.alive and h != u:
			target = 3
	if target > u.rank:
		_promote(u, target)


static func _promote(u, to: int) -> void:
	var old_max: float = u.max_hp
	u.rank = to
	u.max_hp = float(u.stats.get("hp", old_max)) * HP_MULT[to]
	u.hp += u.max_hp - old_max   # the bonus HP arrives as health, not just a bigger bar
	promotions[u.team] += 1
	if to == 4:
		heroes[u.team][u.kind] = u
		u.hero_name = SquadScript.officer_name(100 + int(promotions[u.team]))
	_badge(u)
	G.Morale.add(u.team, 1.5, "promotion")
	var what: String = u.stats.get("name", u.kind)
	var sq := ""
	if u.squad != null:
		sq = " in squad %s" % u.squad.name
	var msg := "A %s%s was promoted to %s." % [what.to_lower(), sq, NAMES[to]]
	if to == 4:
		msg = "%s (%s)%s was promoted to Commander." % [u.hero_name, what, sq]
	last_msg = msg
	if u.team == G.PLAYER and G.hud != null:
		G.hud.message(msg, Color(1.0, 0.9, 0.4))


## Small chevron label over the unit, one pip per rank (a star for Commander).
static func _badge(u) -> void:
	var old = u.get_node_or_null("RankBadge")
	if old != null:
		old.queue_free()
	var l := Label3D.new()
	l.name = "RankBadge"
	l.text = "★" if u.rank >= 4 else "^".repeat(u.rank)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.02
	l.font_size = 48
	l.modulate = Color(1.0, 0.85, 0.3)
	l.position = Vector3(0.0, u.height + 1.1, 0.0)
	u.add_child(l)


## The death line for a Commander ("fell ... after N battles").
static func epitaph(u) -> void:
	if u.rank >= 4 and u.team == G.PLAYER and G.hud != null:
		G.hud.message("%s fell after %d battles." % [u.hero_name, u.battles], Color(1.0, 0.6, 0.4))
	if u.rank >= 4 and heroes[u.team].get(u.kind) == u:
		heroes[u.team].erase(u.kind)


## Selection-panel line: "Rank: Sergeant - 6 battles, 9 kills" (empty for units that do not rank).
static func line(u) -> String:
	if not on() or not eligible(u):
		return ""
	var n: String = ("%s %s" % [NAMES[u.rank], u.hero_name]) if u.rank >= 4 else NAMES[u.rank]
	return "Rank: %s - %d battles, %d kills" % [n, u.battles, u.rank_kills]
