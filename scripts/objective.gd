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
	}


static func win_text(c: Dictionary, g) -> String:
	match c.get("type", ""):
		"credits_earned":
			var amt := int(c.get("amount", 0))
			return "Harvest %s credits of crystals (money in the bank does not count): %s / %s" % [_n(amt), _n(mini(int(g.earned[0]), amt)), _n(amt)]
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
