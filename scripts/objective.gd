# Shardfall - GPL-3.0-or-later
# Plain-English objective text for the HUD box (#69). One entry per win/lose type in levels.gd.
extends RefCounted

const NextSteps = preload("res://scripts/next_steps.gd")
const Drills = preload("res://scripts/drills.gd")


## Returns {"title", "goal", "lose"} for the current level (empty level = Skirmish/Sandbox).
## Every win/lose type used in levels.gd must have text here; SHARDFALL_TEST=objective checks it.
static func describe(level: Dictionary, g) -> Dictionary:
	var win: Dictionary = level.get("win", {"type": "destroy_enemy_buildings"})
	var lose: Dictionary = level.get("lose", {"type": "no_buildings_left"})
	return {
		"title": str(level.get("name", "Skirmish")),
		"goal": win_text(win, g),
		"lose": lose_text(lose),
		"next": next_step(win, g, int(level.get("id", 0))),
	}


## One plain "Next:" line telling the player what to do now. Per-mission steps live in next_steps.gd (#177).
## A level without steps (Skirmish) only gets the harvester advice (#171). "" when there is nothing to say.
## Reads the live game state, never changes it.
static func next_step(c: Dictionary, g, level_id: int = 0) -> String:
	if g == null:
		return ""
	var line: String = NextSteps.line(level_id, g)
	if line != "":
		return line
	if g.count_buildings(0, "refinery", true) > 0 and not g.units.any(func(u): return u.team == 0 and u.kind == "harvester" and u.alive):
		return "Next: build a Harvester ($%d) from UNITS." % int(g.UNITS["harvester"]["cost"])
	return ""


static func win_text(c: Dictionary, g) -> String:
	match c.get("type", ""):
		"credits_earned":
			var amt := int(c.get("amount", 0))
			return "Harvest %s credits of crystals (bank money does not count): %s / %s" % [_n(amt), _n(mini(int(g.earned[0]), amt)), _n(amt)]
		"destroy_enemy_buildings":
			return "Destroy every enemy structure: %d left" % g.count_buildings(1, "", false)
	var drill: String = Drills.win_text(c)   # tactics drills (#182)
	return drill if drill != "" else "Complete the mission"


static func lose_text(c: Dictionary) -> String:
	match c.get("type", ""):
		"no_buildings_left":
			return "You lose if all your buildings are destroyed"
		"no_harvester_and_no_money":
			return "You lose if you have no harvesters and almost no money"
	var drill: String = Drills.lose_text(c)
	return drill if drill != "" else "Do not lose everything"


## 1500 -> "1,500"
static func _n(v: int) -> String:
	var s := str(v)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out
