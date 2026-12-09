# Shardfall - GPL-3.0-or-later
# The plain "Next:" line of the OBJECTIVE panel and the briefing page (#177), one data table per mission.
# Display only: it reads the live game and never changes it. To add a mission, add a row to STEPS.
# Step shapes (checked in order, the first one not done is shown):
#   {"build": "barracks"}            a completed building of that kind
#   {"train": "trooper", "n": 3}     n living units of that kind (n defaults to 1)
#   {"earn": 1000}                   credits brought in by harvesters
#   {"destroy": true}                the enemy structures (shown until the mission ends)
# Names and costs come from the G data tables, so a balance change shows up here by itself.
extends RefCounted

const KEEP_GOING := "Harvesters carry crystals to the Refinery: that is what counts."
const ALL_SET := "Next: all set. Keep going until the goal is done."

const STEPS := {
	1: [{"build": "power"}, {"build": "refinery"}, {"train": "harvester"}, {"earn": 1000}],
	2: [{"build": "barracks"}, {"train": "trooper", "n": 5}, {"destroy": true}],
	3: [{"build": "factory"}, {"train": "tank", "n": 2}, {"train": "trooper", "n": 6}, {"destroy": true}],
	4: [{"build": "factory"}, {"train": "rocket", "n": 3}, {"train": "tank", "n": 2}, {"destroy": true}],
	5: [{"train": "trooper", "n": 4}, {"train": "rocket", "n": 2}, {"build": "factory"}, {"destroy": true}],
	6: [{"train": "scout"}, {"train": "trooper", "n": 4}, {"build": "factory"}, {"destroy": true}],
	7: [{"build": "factory"}, {"train": "trooper", "n": 4}, {"train": "tank", "n": 2}, {"destroy": true}],
	8: [{"build": "bunker"}, {"train": "spy"}, {"train": "trooper", "n": 4}, {"train": "tank", "n": 2}, {"destroy": true}],
	9: [{"train": "scout"}, {"train": "trooper", "n": 4}, {"build": "factory"}, {"train": "tank", "n": 2}, {"destroy": true}],
}


static func steps_for(level_id: int) -> Array:
	if level_id >= 101:   # tactics drills (#182): the steps live with the drill
		return preload("res://scripts/drills.gd").get_level(level_id).get("steps", [])
	return STEPS.get(level_id, [])


## Facts the steps need, read from the live game for team 0.
static func snapshot(g) -> Dictionary:
	var P := 0
	var s := {"b": {}, "ba": {}, "u": {}, "earned": int(g.earned[P]), "enemy_left": g.count_buildings(1, "", false),
		"harv_hurt": false, "power_low": false}
	for k in g.BUILDINGS:
		s["b"][k] = g.count_buildings(P, k, true)
		s["ba"][k] = g.count_buildings(P, k, false)
	for u in g.units:
		if u.team != P or not u.alive:
			continue
		s["u"][u.kind] = int(s["u"].get(u.kind, 0)) + 1
		if u.kind == "harvester" and u.hurt_t > 0.0:
			s["harv_hurt"] = true
	s["power_low"] = int(s["b"].get("power", 0)) > 0 and g.power_made(P) < g.power_used(P)
	return s


static func is_done(step: Dictionary, s: Dictionary) -> bool:
	if step.has("build"):
		return int(s["b"].get(step["build"], 0)) > 0
	if step.has("train"):
		return int(s["u"].get(step["train"], 0)) >= int(step.get("n", 1))
	if step.has("earn"):
		return int(s["earned"]) >= int(step["earn"])
	if step.has("say"):
		return float(G.time) >= float(step["until"])   # drills (#182): a hint line for a while
	return false   # "destroy" and "wave" end with the mission


static func step_text(step: Dictionary, s: Dictionary, g) -> String:
	if step.has("say") or step.has("wave"):
		return preload("res://scripts/drills.gd").step_text(step, g)
	if step.has("build"):
		var k: String = step["build"]
		var d: Dictionary = g.BUILDINGS[k]
		if int(s["ba"].get(k, 0)) > 0:
			return "Next: wait for the %s to finish building." % d["name"]
		var extra := " (it needs the Power Plant first)" if k == "refinery" and int(s["b"].get("power", 0)) == 0 else ""
		return "Next: build a %s ($%d) from STRUCTURES%s." % [d["name"], int(d["cost"]), extra]
	if step.has("train"):
		var k: String = step["train"]
		var d: Dictionary = g.UNITS[k]
		var n: int = int(step.get("n", 1))
		var have: int = int(s["u"].get(k, 0))
		if n == 1:
			return "Next: build a %s ($%d) from UNITS." % [d["name"], int(d["cost"])]
		return "Next: train %d %ss ($%d each) from UNITS (%d of %d)." % [n, d["name"], int(d["cost"]), have, n]
	if step.has("earn"):
		return KEEP_GOING
	return "Next: send your army to destroy the enemy structures (%d left)." % int(s["enemy_left"])


## The urgent lines come first in every mission; "" when nothing is wrong.
static func urgent_text(s: Dictionary, g) -> String:
	if int(s["b"].get("refinery", 0)) > 0 and int(s["u"].get("harvester", 0)) == 0:
		return "Next: build a Harvester ($%d) from UNITS." % int(g.UNITS["harvester"]["cost"])
	if s["harv_hurt"]:
		return "Next: your harvester is under attack, send guards."
	if s["power_low"]:
		return "Next: power is low, build another %s ($%d)." % [g.BUILDINGS["power"]["name"], int(g.BUILDINGS["power"]["cost"])]
	return ""


## The line to show: urgent first, then the first step not done, then a calm "keep going".
static func line(level_id: int, g) -> String:
	var steps: Array = steps_for(level_id)
	if steps.is_empty() or g == null:
		return ""
	return line_from(steps, snapshot(g), g)


static func line_from(steps: Array, s: Dictionary, g) -> String:
	var u: String = urgent_text(s, g)
	if u != "":
		return u
	for st in steps:
		if not is_done(st, s):
			return step_text(st, s, g)
	return ALL_SET
