# Shardfall - GPL-3.0-or-later
extends RefCounted
## Enemy plan per campaign mission (#186): what the enemy (team 1) STARTS with and what its AI BUILDS over time.
## Before this, missions 1-8 gave the enemy only a Command Center (and mission 9 three buildings), so the AI had
## no factory or barracks to train from and the fights were against one or two units. levels.gd calls apply() when
## a mission is loaded; ai.gd reads plan_for() and builds the timed entries with its normal rebuild logic.
## Cells are building cells (2 m per cell), unit spots are world metres. Same prices and rules as the player.
## Missions 1-3 stay light on purpose (they teach economy, power and the first troopers); from 5 on the
## enemy has power, a factory, defences and 4+ units (MIN_* below, checked by SHARDFALL_TEST=enemyforce).

const MIN_FROM_MISSION := 5
const MIN_UNITS := 4
const DEFENCE := ["turret", "popup", "bunker"]

# The skirmish enemy base, in build order of importance.
const HQ := ["hq", [78, 18]]
const P1 := ["power", [73, 18]]
const P2 := ["power", [88, 18]]
const REF := ["refinery", [79, 25]]
const BAR := ["barracks", [72, 22]]
const FAC := ["factory", [84, 22]]
const T1 := ["turret", [74, 30]]
const T2 := ["turret", [84, 30]]
const POP := ["popup", [79, 31]]

# mission -> {"b": start buildings, "u": start units [kind, x, z, n], "plan": [[kind, [cx, cy], at_seconds], ...]}
const PLANS := {
	# Tim 2026-12-24: mission 2 starts level. The same as the player's base and men (and money, levels.gd); the barracks
	# is built and paid for during play, as the player's is. #205: no turrets before mission 5.
	2: {"b": [HQ, P1, REF], "u": [["harvester", 156, 50, 1], ["trooper", 150, 64, 2]], "plan": [["barracks", [72, 22], 60]]},
	3: {"b": [HQ, P1, REF, BAR], "u": [["harvester", 156, 50, 1], ["trooper", 150, 64, 4], ["tank", 156, 66, 1]],
		"plan": [["factory", [84, 22], 240], ["power", [88, 18], 300]]},
	4: {"b": [HQ, P1, REF, BAR, FAC], "u": [["harvester", 156, 50, 1], ["trooper", 150, 64, 4], ["rocket", 148, 66, 2], ["tank", 156, 66, 1]],
		"plan": [["power", [88, 18], 200]]},
	5: {"b": [HQ, P1, P2, REF, BAR, FAC, T1, T2, POP], "u": [["harvester", 156, 50, 1], ["trooper", 150, 64, 4], ["rocket", 148, 66, 2], ["tank", 156, 66, 2]], "plan": []},
	6: {"b": [HQ, P1, P2, REF, BAR, FAC, T1, T2, POP], "u": [["harvester", 156, 50, 1], ["trooper", 150, 64, 4], ["rocket", 148, 66, 2], ["tank", 156, 66, 2]], "plan": []},
	7: {"b": [HQ, P1, P2, REF, BAR, FAC, T1, T2, POP], "u": [["harvester", 156, 50, 1], ["trooper", 150, 64, 5], ["rocket", 148, 66, 2], ["tank", 156, 66, 2]],
		"plan": [["turret", [68, 28], 300]]},
	8: {"b": [HQ, P1, P2, REF, BAR, FAC, T1, T2, POP], "u": [["harvester", 156, 50, 1], ["trooper", 150, 64, 5], ["rocket", 148, 66, 3], ["tank", 156, 66, 3]],
		"plan": [["turret", [68, 28], 240], ["turret", [90, 28], 300]]},
	# Mission 9 (river): harder than 8. Full base plus an outpost on the far bank at the bridge head (two turrets, a
	# popup, a guard squad) and the AI keeps building turrets. The outpost stays clear of the harvester road to the
	# crystal field near (150, 85), and idle guns do not pick the bridge as a target (g.gd find_enemy), so the
	# crossing stays open until someone uses it.
	9: {"b": [HQ, P1, P2, REF, BAR, FAC, T1, T2, POP, ["turret", [68, 30]], ["turret", [70, 40]], ["popup", [69, 35]]],
		"u": [["harvester", 156, 50, 1], ["trooper", 150, 64, 5], ["rocket", 148, 66, 3], ["tank", 156, 66, 3],
			["trooper", 134, 70, 3], ["rocket", 138, 76, 2], ["tank", 138, 72, 1]],
		"plan": [["turret", [68, 28], 200], ["turret", [90, 28], 260], ["turret", [66, 44], 300]]},
}


# Difficulty in missions 2-8 (#204b). Normal (1) is exactly today's game, every number 1.0 / 0. Hard = the first wave
# and the gaps between waves come sooner, timed builds come sooner, and the enemy starts with more men; Easy is the mirror.
# first = scales the first wave timer (120 s), wait = scales the gap between waves, build = scales the plan times,
# troopers / tanks = extra men added to the start force (tanks only from mission 3).
const DIFF := {
	0: {"first": 1.4, "wait": 1.3, "build": 1.3, "troopers": -1, "tanks": 0},
	1: {"first": 1.0, "wait": 1.0, "build": 1.0, "troopers": 0, "tanks": 0},
	2: {"first": 0.65, "wait": 0.8, "build": 0.8, "troopers": 2, "tanks": 1},
}


static func diff_mods(id: int) -> Dictionary:
	if id < 2 or id > 8:
		return DIFF[1]
	return DIFF[clampi(G.Features.difficulty(), 0, 2)]


static func plan_for(id: int) -> Array:
	return PLANS.get(id, {}).get("plan", [])


## Replaces the enemy's start in `lv` (a duplicated level dictionary) with the plan for its mission.
static func apply(lv: Dictionary) -> void:
	var id := int(lv.get("id", 0))
	if not PLANS.has(id):
		return
	var p: Dictionary = PLANS[id]
	var blds: Array = (lv["start"]["buildings"] as Array).filter(func(b): return int(b[1]) != 1)
	for b in p["b"]:
		blds.append([b[0], 1, b[1]])
	var units: Array = (lv["start"]["units"] as Array).filter(func(u): return int(u[1]) != 1)
	var dm := diff_mods(id)
	for u in p["u"]:
		var n := int(u[3])
		if u[0] == "trooper":
			n = maxi(1, n + int(dm["troopers"]))
		elif u[0] == "tank" and id >= 3:
			n += int(dm["tanks"])
		for i in n:
			units.append([u[0], 1, [float(u[1]) + (i % 4) * 2.0, float(u[2]) + (i / 4) * 2.0]])
	lv["start"]["buildings"] = blds
	lv["start"]["units"] = units
	var plan: Array = []
	for e in p["plan"]:
		plan.append([e[0], e[1], float(e[2]) * float(dm["build"])])
	lv["enemy_plan"] = plan
	lv["enemy_pace"] = {"first": dm["first"], "wait": dm["wait"]}


## What the enemy has at the start of a (level) dictionary: {"buildings": n, "power": n, "factory": n, "defence": n, "units": n}.
static func start_force(lv: Dictionary) -> Dictionary:
	var f := {"buildings": 0, "power": 0, "factory": 0, "defence": 0, "units": 0}
	for b in lv.get("start", {}).get("buildings", []):
		if int(b[1]) != 1:
			continue
		f["buildings"] += 1
		if b[0] == "power":
			f["power"] += 1
		if b[0] == "factory":
			f["factory"] += 1
		if b[0] in DEFENCE:
			f["defence"] += 1
	for u in lv.get("start", {}).get("units", []):
		if int(u[1]) == 1:
			f["units"] += 1
	return f


## True when the start force is big enough for the mission number (missions 1-4 have no minimum).
static func meets_minimum(id: int, f: Dictionary) -> bool:
	if id < MIN_FROM_MISSION or id >= 101:
		return true
	return f["power"] >= 1 and f["factory"] >= 1 and f["defence"] >= 1 and f["units"] >= MIN_UNITS


## #205: one plain line per side for the briefing, "Enemy starts with: ...", from the level's start lists.
## `team` 1 = enemy, 0 = you. Counts buildings and units by display name; "" when the level lists none.
static func start_text(lv: Dictionary, team: int) -> String:
	var parts: PackedStringArray = []
	var counts := {}
	for b in lv.get("start", {}).get("buildings", []):
		if int(b[1]) == team and b[0] != "bridge":
			counts[str(G.BUILDINGS[b[0]]["name"])] = int(counts.get(str(G.BUILDINGS[b[0]]["name"]), 0)) + 1
	for u in lv.get("start", {}).get("units", []):
		if int(u[1]) == team:
			var nm := str(G.UNITS[u[0]]["name"])
			counts[nm] = int(counts.get(nm, 0)) + 1
	for k in counts:
		parts.append("%d %s" % [counts[k], k] if counts[k] > 1 else str(k))
	var txt := ", ".join(parts)
	if team == 1:
		var later: Array = lv.get("enemy_plan", [])
		if not later.is_empty():
			var names: PackedStringArray = []
			for e in later:
				names.append("%s (~%d min)" % [str(G.BUILDINGS[e[0]]["name"]), int(round(float(e[2]) / 60.0))])
			txt += ". Builds later: " + ", ".join(names)
	return txt
