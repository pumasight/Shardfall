# Shardfall - GPL-3.0-or-later
extends RefCounted
## BATTLE card maths (Job change #134). DISPLAY ONLY: nothing here is read by the sim or the AI,
## so replays and hashes are unchanged.
##
## Every ~2 s of game time we compare "you" with "the enemy" on five factors, each -1 (losing badly)
## to +1 (winning badly). The score is their weighted blend, smoothed so the marker does not jitter.
## By default the enemy side only counts what the player KNOWS (buildings seen, units in sight or
## last seen); anything unseen is "unknown" and counts as even. The F4 switch "Exact balance"
## (feature "battle_exact", off by default) reads the real enemy state instead, for testing.

## Tunable weights (they add up to 1). Change them here only.
const WEIGHTS := {"economy": 0.25, "army": 0.30, "base": 0.20, "power": 0.10, "fights": 0.15}
const FACTOR_NAMES := {"economy": "Economy", "army": "Army", "base": "Base", "power": "Power", "fights": "Fights"}
const STEP := 2.0            # game seconds between updates
const SMOOTH := 0.25         # share of the new reading blended in per update
const TREND_WINDOW := 60.0   # the arrow compares with this many game seconds ago
const TREND_EPS := 0.08      # change needed for "improving" / "slipping"
const FIGHT_WINDOW := 60.0   # kills and losses are counted over this long
const START_GRACE := 20.0    # before this the card just says "Even"
## Buildings that count extra in the Base factor (the card says production and HQ matter most).
const BASE_BONUS := {"hq": 2.0, "barracks": 1.5, "factory": 1.5, "refinery": 1.2}

var score := 0.0             # smoothed, -1..1
var trend := 0.0             # score now minus score TREND_WINDOW ago
var factors := {}            # name -> -1..1 (latest reading)
var unknown := []            # factor names that could not be judged (enemy unseen)
var line := "Even game: keep building."
var _next_t := 0.0
var _hist: Array = []        # [game time, score]
var _fights: Array = []      # [game time, my losses total, enemy losses total]
var history: Array = []      # [game time, score] every STEP, for the recap graph (capped)


## Plain ratio -1..1: +1 = all mine, -1 = all theirs, 0 = even or both empty.
static func ratio(a: float, b: float) -> float:
	var t := a + b
	if t <= 0.001:
		return 0.0
	return clampf((a - b) / t, -1.0, 1.0)


## Pure scoring. `me` / `foe`: {army, base, harvesters, known_army, known_base, known_harvesters}.
## `power_ratio` = my power made / used (0 = unknown). `fights` = [my recent losses, enemy recent losses].
## Returns {raw, factors, unknown}.
static func evaluate(me: Dictionary, foe: Dictionary, power_ratio: float, fights: Array) -> Dictionary:
	var f := {}
	var unk := []
	if foe.get("known_harvesters", false) or float(me.get("harvesters", 0)) == 0.0:
		f["economy"] = ratio(float(me["harvesters"]), float(foe.get("harvesters", 0)))
	else:
		f["economy"] = 0.0
		unk.append("economy")
	if foe.get("known_army", false):
		f["army"] = ratio(float(me["army"]), float(foe["army"]))
	else:
		f["army"] = 0.0
		unk.append("army")
	if foe.get("known_base", false):
		f["base"] = ratio(float(me["base"]), float(foe["base"]))
	else:
		f["base"] = 0.0
		unk.append("base")
	f["power"] = 0.0 if power_ratio <= 0.0 else clampf((power_ratio - 1.0) * 2.0, -1.0, 0.3)
	f["fights"] = ratio(float(fights[1]), float(fights[0])) if (fights[0] + fights[1]) >= 2 else 0.0
	var raw := 0.0
	for k in WEIGHTS:
		raw += float(WEIGHTS[k]) * float(f[k])
	return {"raw": raw, "factors": f, "unknown": unk}


## Words for the score (used in the card and the recap).
static func word(s: float) -> String:
	if s <= -0.45:
		return "LOSING"
	if s <= -0.15:
		return "BEHIND"
	if s < 0.15:
		return "EVEN"
	if s < 0.45:
		return "AHEAD"
	return "WINNING"


static func trend_mark(t: float) -> String:
	if t >= TREND_EPS:
		return "improving"
	if t <= -TREND_EPS:
		return "slipping"
	return "steady"


## One plain-English line: the first rule that fits wins (most urgent first).
static func advice(f: Dictionary, unk: Array, s: float, game_time: float) -> String:
	if f.get("economy", 0.0) <= -0.4:
		return "Behind on income: protect your harvesters, build another."
	if f.get("power", 0.0) <= -0.3:
		return "Power is low: build a Power Plant."
	if unk.has("army") and unk.has("base") and game_time > 60.0:
		return "Enemy army unknown: send a scout."
	if f.get("army", 0.0) <= -0.35:
		return "Outnumbered: fall back to your defences and train units."
	if f.get("fights", 0.0) <= -0.4:
		if not G.hills.is_empty():
			return "Losing fights: group up and climb a hill (^ units take less fire)."   # #172: points at the marker
		return "Losing fights: group up, use cover and high ground."
	if f.get("base", 0.0) <= -0.4:
		return "Base is thin: add production or defences."
	if f.get("army", 0.0) >= 0.35 and s > 0.15:
		return "Army ahead: press the attack before they recover."
	if s >= 0.15:
		return "Ahead: keep expanding and keep scouting."
	if unk.has("economy"):
		return "Enemy income unknown: look for their harvesters."
	return "Even game: keep building and watch your flanks."


func _army_value(units: Array, team: int, seen_only: bool, ghosts: Dictionary) -> Dictionary:
	var army := 0.0
	var harv := 0
	var any := false
	var counted := {}
	for u in units:
		if u.team != team or not u.alive:
			continue
		if seen_only and not u.visible and not ghosts.has(u.get_instance_id()):
			continue
		any = true
		counted[u.get_instance_id()] = true
		if u.kind == "harvester":
			harv += 1
			continue
		var cost := float(G.UNITS[u.kind].get("cost", 100))
		var hp_share := clampf(u.hp / maxf(u.max_hp, 1.0), 0.0, 1.0)
		var w := 1.0 if float(G.UNITS[u.kind].get("range", 0.0)) > 0.0 else 0.4   # unarmed units count less
		army += cost * (0.4 + 0.6 * hp_share) * w
	return {"army": army, "harvesters": harv, "any": any}


func _base_value(buildings: Array, team: int, seen_only: bool) -> Dictionary:
	var v := 0.0
	var any := false
	for b in buildings:
		if b.team != team or not b.alive or b.constructing or not G.BUILDINGS.has(b.kind):   # #143: bridges are not bases
			continue
		if seen_only and not b.seen:
			continue
		any = true
		var cost := maxf(float(G.BUILDINGS[b.kind].get("cost", 0)), 300.0)   # the HQ is free but matters
		v += cost * float(BASE_BONUS.get(b.kind, 1.0)) * clampf(b.hp / maxf(b.max_hp, 1.0), 0.0, 1.0)
	return {"base": v, "any": any}


## Called every frame by the HUD with the live game; does the work once per STEP of game time.
## `ghosts` = main.last_seen (enemy units that just left sight).
func update(g, ghosts: Dictionary, exact: bool) -> void:
	if g.time < _next_t:
		return
	_next_t = g.time + STEP
	var me_u := _army_value(g.units, g.PLAYER, false, ghosts)
	var foe_u := _army_value(g.units, g.ENEMY, not exact, ghosts)
	var me_b := _base_value(g.buildings, g.PLAYER, false)
	var foe_b := _base_value(g.buildings, g.ENEMY, not exact)
	# a unit count from fog is "known" only when we have seen at least one enemy unit; harvesters likewise
	var me := {"army": me_u["army"], "base": me_b["base"], "harvesters": me_u["harvesters"]}
	var foe := {"army": foe_u["army"], "base": foe_b["base"], "harvesters": foe_u["harvesters"],
		"known_army": exact or foe_u["any"], "known_base": exact or foe_b["any"],
		"known_harvesters": exact or int(foe_u["harvesters"]) > 0}
	_fights.append([g.time, int(g.stats["units_lost"][g.PLAYER]) + int(g.stats["bldgs_lost"][g.PLAYER]),
		int(g.stats["units_lost"][g.ENEMY]) + int(g.stats["bldgs_lost"][g.ENEMY])])
	while _fights.size() > 1 and g.time - float(_fights[0][0]) > FIGHT_WINDOW:
		_fights.pop_front()
	var f0: Array = _fights[0]
	var last: Array = _fights[_fights.size() - 1]
	var fights := [int(last[1]) - int(f0[1]), int(last[2]) - int(f0[2])]
	var used: int = g.power_used(g.PLAYER)
	var pr := 0.0 if used <= 0 else float(g.power_made(g.PLAYER)) / float(used)
	var r := evaluate(me, foe, pr, fights)
	factors = r["factors"]
	unknown = r["unknown"]
	if g.time < START_GRACE:
		score = 0.0
	else:
		score += (float(r["raw"]) - score) * SMOOTH
	_hist.append([g.time, score])
	while _hist.size() > 1 and g.time - float(_hist[0][0]) > TREND_WINDOW:
		_hist.pop_front()
	trend = score - float(_hist[0][1])
	line = advice(factors, unknown, score, g.time)
	history.append([g.time, score])
	if history.size() > 600:
		history.remove_at(0)   # about 20 minutes of readings


## The three factors that move the score most, as [name, value] pairs, biggest weighted size first.
func top_factors() -> Array:
	var out := []
	for k in WEIGHTS:
		out.append([k, float(factors.get(k, 0.0))])
	out.sort_custom(func(a, b): return absf(a[1]) * float(WEIGHTS[a[0]]) > absf(b[1]) * float(WEIGHTS[b[0]]))
	return out.slice(0, 3)
