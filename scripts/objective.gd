# Shardfall - GPL-3.0-or-later
# Plain-English objective text for the HUD box (#69). One entry per win/lose type in levels.gd.
extends RefCounted


## Returns {"title", "goal", "lose"} for the current level (empty level = Skirmish/Sandbox).
## Every win/lose type used in levels.gd must have text here; SHARDFALL_TEST=objective checks it.
static func describe(level: Dictionary, g) -> Dictionary:
	var win: Dictionary = level.get("win", {"type": "destroy_enemy_buildings"})
	var lose: Dictionary = level.get("lose", {"type": "no_buildings_left"})
	return {
		"title": str(level.get("name", "Skirmish")),
		"goal": win_text(win, g),
		"lose": lose_text(lose),
		"next": next_step(win, g),
	}


## One plain "Next:" line telling the player what to do now (mission 1: power plant, refinery, harvester, deliver).
## "" when there is nothing to say. Reads the live game state, never changes it.
static func next_step(c: Dictionary, g) -> String:
	if g == null:
		return ""
	var P: int = 0
	if c.get("type", "") != "credits_earned":
		# Other missions: only the harvester advice (#171). Nothing to say until a Refinery stands.
		if g.count_buildings(P, "refinery", true) > 0 and not g.units.any(func(u): return u.team == P and u.kind == "harvester" and u.alive):
			return "Next: build a Harvester ($%d) from UNITS." % int(g.UNITS["harvester"]["cost"])
		return ""
	for kind in ["power", "refinery"]:
		var done: int = g.count_buildings(P, kind, true)
		var any: int = g.count_buildings(P, kind, false)
		var nm: String = g.BUILDINGS[kind]["name"]
		var cost: int = g.BUILDINGS[kind]["cost"]
		if done == 0:
			if any > 0:
				return "Next: wait for the %s to finish building." % nm
			var extra := " (it needs the Power Plant first)" if kind == "refinery" else ""
			return "Next: build a %s ($%d) from STRUCTURES%s." % [nm, cost, extra]
	var harv := 0
	for u in g.units:
		if u.team == P and u.kind == "harvester" and u.alive:
			harv += 1
	if harv == 0:
		return "Next: build a Harvester ($%d) from UNITS." % int(g.UNITS["harvester"]["cost"])
	return "Harvesters carry crystals to the Refinery: that is what counts."


static func win_text(c: Dictionary, g) -> String:
	match c.get("type", ""):
		"credits_earned":
			var amt := int(c.get("amount", 0))
			return "Harvest %s credits of crystals (bank money does not count): %s / %s" % [_n(amt), _n(mini(int(g.earned[0]), amt)), _n(amt)]
		"destroy_enemy_buildings":
			return "Destroy every enemy structure: %d left" % g.count_buildings(1, "", false)
	return "Complete the mission"


static func lose_text(c: Dictionary) -> String:
	match c.get("type", ""):
		"no_buildings_left":
			return "You lose if all your buildings are destroyed"
		"no_harvester_and_no_money":
			return "You lose if you have no harvesters and almost no money"
	return "Do not lose everything"


## 1500 -> "1,500"
static func _n(v: int) -> String:
	var s := str(v)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out
