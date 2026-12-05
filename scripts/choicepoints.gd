# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #92b: designed CHOICE POINTS for campaign levels. A short, non-graphic message with 2-3 options.
## Option 1 is always the neutral one and is taken by itself after TIMEOUT seconds (the game keeps running,
## no forced pause). Savage options give a real tactical gain (credits) and a recorded cost (conscience.gd);
## humane options cost a little now and earn record. The list is data: one entry per level, easy to extend.
## Only runs on campaign levels (level id > 0). Skirmish, tests and AI-vs-AI never see them unless forced.
## Rules are the same for any side; only the player gets prompts (the AI has no campaign).

const TIMEOUT := 30.0
## level id -> list of {id, at (game seconds), text, options: [{label, key ("" = neutral), credits}]}
const POINTS := {
	2: [
		{"id": "l2_surrender", "at": 150.0, "text": "A frightened enemy patrol offers to lay down its arms. You are short of supplies.",
			"options": [
				{"label": "Wave them off, stay on guard", "key": "", "credits": 0},
				{"label": "Accept (costs 100 credits upkeep)", "key": "cp_accept_mercy", "credits": -100},
				{"label": "Refuse and take their kit (+250 credits)", "key": "cp_refuse_mercy", "credits": 250}]},
	],
	3: [
		{"id": "l3_truce", "at": 180.0, "text": "The enemy sends word of a truce while their guard is down.",
			"options": [
				{"label": "Ignore the message", "key": "", "credits": 0},
				{"label": "Keep the truce", "key": "cp_keep_truce", "credits": 0},
				{"label": "Strike now (+300 credits of loot)", "key": "cp_strike_truce", "credits": 300}]},
		{"id": "l3_bridge", "at": 360.0, "text": "A squad is pinned at the crossing with no cover or backup.",
			"options": [
				{"label": "Leave it to the officer", "key": "", "credits": 0},
				{"label": "Pull back (costs 100 credits, ground lost)", "key": "cp_pull_back", "credits": -100},
				{"label": "Hold the line (+200 credits)", "key": "cp_hold_line", "credits": 200}]},
	],
	7: [
		{"id": "l7_surrender", "at": 240.0, "text": "Scouts report an enemy patrol lost in the trees, asking to give up.",
			"options": [
				{"label": "Leave them be", "key": "", "credits": 0},
				{"label": "Accept (costs 100 credits upkeep)", "key": "cp_accept_mercy", "credits": -100},
				{"label": "Refuse and take their kit (+250 credits)", "key": "cp_refuse_mercy", "credits": 250}]},
	],
	8: [
		{"id": "l8_truce", "at": 240.0, "text": "A truce is offered while your bunkers are being built.",
			"options": [
				{"label": "Ignore the message", "key": "", "credits": 0},
				{"label": "Keep the truce", "key": "cp_keep_truce", "credits": 0},
				{"label": "Strike now (+300 credits of loot)", "key": "cp_strike_truce", "credits": 300}]},
	],
}

static var force_mode := -1     # tests only: 0 off, 1 on
static var done: Dictionary = {}    # point id -> option index taken
static var open_point: Dictionary = {}   # the point waiting for an answer ({} = none)
static var opened_at := 0.0
static var _panel = null        # Control shown by the HUD (null in headless tests)


static func reset() -> void:
	done = {}
	open_point = {}
	_panel = null


static func enabled() -> bool:
	if force_mode >= 0:
		return force_mode == 1
	if OS.get_environment("SHARDFALL_TEST") != "":
		return false
	return G.Conscience.enabled() and G.Features.on("choicepoints") and G.Conscience.level_id() > 0


static func points_for(level: int) -> Array:
	return POINTS.get(level, [])


## Called every sim step: opens the next point when its time has come, times out an open one.
static func tick(_delta: float) -> void:
	if not enabled():
		return
	if not open_point.is_empty():
		if G.time - opened_at >= TIMEOUT:
			choose(0, true)
		return
	for p in points_for(G.Conscience.level_id()):
		if not done.has(p["id"]) and G.time >= float(p["at"]):
			_open(p)
			return


static func _open(p: Dictionary) -> void:
	open_point = p
	opened_at = G.time
	var lines: PackedStringArray = [str(p["text"])]
	for i in p["options"].size():
		lines.append("  %d: %s" % [i + 1, p["options"][i]["label"]])
	if G.hud != null:
		G.hud.message("DECISION - " + "\n".join(lines) + "\n(press the number; %d: after %d s)" % [1, int(TIMEOUT)], Color(1.0, 0.9, 0.5))
	if G.Recap != null:
		G.Recap.note("choice", "you", "decision: " + str(p["text"]))


## Answer the open point with option index `i` (0-based). Returns false when nothing is waiting.
static func choose(i: int, by_timeout: bool = false) -> bool:
	if open_point.is_empty() or i < 0 or i >= open_point["options"].size():
		return false
	var opt: Dictionary = open_point["options"][i]
	done[open_point["id"]] = i
	var cr: int = int(opt["credits"])
	if cr != 0:
		G.money[G.PLAYER] = maxi(0, G.money[G.PLAYER] + cr)
	if str(opt["key"]) != "":
		G.Conscience.record(G.PLAYER, str(opt["key"]))
	if G.hud != null:
		G.hud.message("%s%s" % [("(no answer) " if by_timeout else "You chose: "), opt["label"]], Color(0.9, 0.85, 0.6))
	if G.Recap != null:
		G.Recap.note("choice", "you", "chose: " + str(opt["label"]))
	open_point = {}
	return true
