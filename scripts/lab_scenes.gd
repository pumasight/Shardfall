# Shardfall - GPL-3.0-or-later
extends RefCounted
## Playtest Lab scenes (#124). One entry per thing Tim should look at, each set up with one key press.
## id (unique), title, look (one line: what to look for), rev (bump it when the thing changes, so an old rating
## is marked "older build"), group, setup. Setup positions are metres relative to the lab centre (x, z).
## setup: {"units": [[kind, team, [dx, dz]], ...], "buildings": [[kind, team, [dx, dz]], ...], "hurt": {index: hp fraction}}
## team 0 = you, team 1 = dummy opponent (no AI in the lab). Dummies are the "targets" the scene needs.
## The job adds one entry per "Try in the game" line each session (see JOURNAL standing rule).

const SCENES := [
	{"id": "inf_trooper", "group": "infantry", "title": "Trooper vs dummies", "rev": "base",
		"look": "Short-range rifle. Does it read as a light infantry unit next to a tank and a rocket trooper?",
		"setup": {"units": [["trooper", 0, [-8, 0]], ["trooper", 0, [-8, 3]], ["trooper", 1, [8, 0]], ["tank", 1, [10, 5]]], "buildings": []}},
	{"id": "inf_rocket", "group": "infantry", "title": "Rocket Trooper vs a tank", "rev": "base",
		"look": "Longer range than a trooper, strong against the tank, weak against infantry. Feels right?",
		"setup": {"units": [["rocket", 0, [-10, 0]], ["trooper", 0, [-10, 3]], ["tank", 1, [8, 0]], ["trooper", 1, [8, 4]]], "buildings": []}},
	{"id": "veh_buggy", "group": "vehicles", "title": "Raider Buggy: fast and fragile", "rev": "base",
		"look": "Fast, chews infantry, loses to a tank. Do the speed and the weak armour feel like a raider?",
		"setup": {"units": [["buggy", 0, [-10, 0]], ["buggy", 0, [-10, 4]], ["trooper", 1, [8, 0]], ["trooper", 1, [8, 3]], ["tank", 1, [12, 8]]], "buildings": []}},
	{"id": "veh_tank", "group": "vehicles", "title": "Battle Tank vs infantry and a building", "rev": "base",
		"look": "Heavy shells, slow turn. Good against vehicles and buildings, poor against infantry. Does it read as the backbone?",
		"setup": {"units": [["tank", 0, [-10, 0]], ["tank", 0, [-10, 5]], ["trooper", 1, [8, 0]], ["rocket", 1, [8, 4]]], "buildings": [["turret", 1, [14, -6]]]}},
	{"id": "sup_medic", "group": "support", "title": "Medic heals troopers, not tanks", "rev": "#27",
		"look": "Green pulse on the hurt trooper only; the hurt tank stays hurt. Is the effect easy to see?",
		"setup": {"units": [["trooper", 0, [0, 0]], ["tank", 0, [6, 0]], ["medic", 0, [0, 3]]], "buildings": [], "hurt": {"0": 0.4, "1": 0.4}}},
	{"id": "sup_sensor", "group": "support", "title": "Sensor Drone sees far", "rev": "#114",
		"look": "A faint circle and a turning beam show how far it sees. Does the enemy group get revealed early and does the beam look good?",
		"setup": {"units": [["sensor", 0, [-10, 0]], ["tank", 1, [30, 0]], ["trooper", 1, [32, 3]]], "buildings": []}},
	{"id": "sup_scout", "group": "support", "title": "Scout heads out by itself", "rev": "#113",
		"look": "Give it no order: it should explore and run from danger on its own. Does it feel clever or silly?",
		"setup": {"units": [["scout", 0, [0, 0]], ["trooper", 1, [20, 20]]], "buildings": []}},
	{"id": "art_mortar", "group": "artillery", "title": "Mortar needs eyes", "rev": "#15",
		"look": "Long arcing shells, a blind zone close in, fragile. Does it shoot only what your side sees (try with and without the sensor)?",
		"setup": {"units": [["mortar", 0, [-12, 0]], ["tank", 1, [30, 0]], ["trooper", 1, [32, 3]], ["sensor", 0, [-6, 6]]], "buildings": []}},
	{"id": "art_sniper", "group": "artillery", "title": "Sniper picks off infantry", "rev": "base",
		"look": "Very long range, kills infantry, hardly scratches vehicles. Clear what it is for?",
		"setup": {"units": [["sniper", 0, [-14, 0]], ["trooper", 1, [20, 0]], ["tank", 1, [22, 4]]], "buildings": []}},
	{"id": "feat_closebox", "group": "features", "title": "Close-window box (#125)", "rev": "#125",
		"look": "Click the window X (or Alt+F4) in a normal game with unsaved progress: a box offers Save and quit / Quit without saving / Keep playing and the game pauses. Esc or Keep playing resumes. (The lab has its own close handling, so test this in a normal game.)",
		"setup": {"units": [["trooper", 0, [-8, 0]]], "buildings": []}},
	{"id": "feat_layouts", "group": "features", "title": "Named panel layouts (#126)", "rev": "#126",
		"look": "F4: 'Layout: Default' button cycles Default / Classic / My layout; 'Reset to the chosen layout', 'Save current as My layout', 'Export my layout' (writes ~/Shardfall-layout.json). Moving a card makes it My layout. Classic takes effect next game.",
		"setup": {"units": [["trooper", 0, [-8, 0]]], "buildings": []}},
	{"id": "feat_music", "group": "features", "title": "Music: calm to combat and back (#123)", "rev": "#123",
		"look": "Needs track files in assets/music/ (none shipped yet: silent otherwise). When your trooper is shot the music should fade to the combat track over 3 s and back about 20 s after the fight. Options page: Music on/off and volume.",
		"setup": {"units": [["trooper", 0, [-8, 0]], ["tank", 1, [8, 0]]], "buildings": []}},
	{"id": "feat_incoming", "group": "features", "title": "Incoming-fire marker (#119)", "rev": "#119",
		"look": "A mortar you cannot see hits your trooper: an approximate 'incoming' marker should appear toward the shooter. Is it helpful, not noisy?",
		"setup": {"units": [["trooper", 0, [0, 0]], ["trooper", 0, [2, 2]], ["mortar", 1, [34, 0]]], "buildings": []}},
	{"id": "feat_gather", "group": "features", "title": "Squad leader gathers the squad (#111)", "rev": "#111",
		"look": "Spread troopers should walk toward their leader and stay together. Does it look orderly?",
		"setup": {"units": [["trooper", 0, [0, 0]], ["trooper", 0, [14, 6]], ["trooper", 0, [-12, 8]], ["trooper", 0, [6, -12]]], "buildings": []}},
]

static var _all: Array = []


## Scenes + one generated card per unit and building kind (new kinds appear by themselves). Cards live in the Full list;
## in the Quick check a card shows up only when its numbers changed since it was rated (its rev is a hash of the stats).
static func all() -> Array:
	if _all.is_empty():
		_all = SCENES.duplicate()
		for k in G.UNITS:
			_all.append(_card("unit", k, G.UNITS[k]))
		for k in G.BUILDINGS:
			_all.append(_card("building", k, G.BUILDINGS[k]))
	return _all


static func _card(type: String, kind: String, d: Dictionary) -> Dictionary:
	var stats: Array = []
	for key in ["cost", "hp", "speed", "range", "sight", "dmg", "rof", "power", "weapon", "armor"]:
		if d.has(key):
			stats.append("%s %s" % [key, str(d[key])])
	var dummies: Array = [["trooper", 1, [10, 0]], ["tank", 1, [12, 5]]]
	var setup: Dictionary = {"units": dummies, "buildings": []}
	if type == "unit":
		setup.units = [[kind, 0, [-8, 0]]] + dummies
	else:
		setup.buildings = [[kind, 0, [-8, 0]]]
	return {"id": "card_%s_%s" % [type, kind], "group": "cards", "card": true, "rev": str(str(d).hash()),
		"title": "%s (%s card)" % [d.get("name", kind), type],
		"look": "%s. Does it feel right, read well, behave sensibly next to a trooper and a tank?" % ", ".join(stats), "setup": setup}
