# Shardfall - GPL-3.0-or-later
extends RefCounted
## Campaign level data. Each level teaches ONE new idea by play.
## main.gd reads it when SHARDFALL_LEVEL=<id> is set; with no level set, the skirmish map (level 0) runs as before.
## Coordinates: buildings use grid cells (Vector2i, 2 m per cell); units use world metres (x, z) on the same map.
## "unlocks" lists what the HUD should offer on that level (hud.gd hides every build/train button not in this list when a level is loaded).
## "stage" is the warfare-ladder step the mission teaches (#182; stage 6, tech and numbers, has no mission yet).
## "win" and "lose" are descriptions for now; the checks are not written yet (see reports/campaign-order.md).

const LEVELS := {
	1: {
		"id": 1,
		"map": "desert",
		"name": "First Steps",
		"lesson": "Crystals are money. Send the harvester to work and build a refinery.",
		"stage": "Stage 1, economy first. Power plant, refinery, two or three harvesters, and a small screen of men at the base and at the field.",
		"unlocks": ["power", "refinery", "harvester"],
		"money": [1000, 0],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["hq", 1, [78, 18]]],
			"units": [["harvester", 0, [46, 146]], ["trooper", 0, [46, 139]], ["trooper", 0, [48, 139]]],
		},
		"win": {"type": "credits_earned", "amount": 1000},
		"lose": {"type": "no_harvester_and_no_money"},
		"hints": [
			"Your men follow an officer. Press 1 to pick him, then right-click the ground: his whole squad goes.",
			"Crystals are the only income. Select the harvester and right-click crystals to start mining.",
			"A refinery needs power. Build a power plant first, then the refinery.",
		],
		"par_minutes": 8,
	},
	2: {
		"id": 2,
		"map": "desert",
		"name": "Keep the Lights On",
		"lesson": "No power, no production. Keep the plant ahead of what you build.",
		"stage": "Stage 2, early security. Five to seven rifle men from the barracks (a squad holds at most 7), a few on high ground over the base and the field.",
		"unlocks": ["power", "refinery", "barracks", "harvester", "trooper"],
		"money": [1000, 1000],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["hq", 1, [78, 18]]],
			"units": [["harvester", 0, [46, 146]], ["trooper", 0, [46, 139]], ["trooper", 0, [48, 139]], ["trooper", 1, [150, 64]]],
		},
		"win": {"type": "destroy_enemy_buildings"},
		"lose": {"type": "no_buildings_left"},
		"hints": [
			"Troopers join an officer by themselves. With no orders from you, he guards the base.",
			"Your harvester is your income. Pick an officer with 1, then Alt+4: his squad guards the harvester.",
			"When power goes red, production slows. Build a second power plant.",
		],
		"par_minutes": 8,
	},
	3: {
		"id": 3,
		"map": "desert",
		"name": "Iron",
		"lesson": "Vehicles beat infantry in the open. Infantry need cover.",
		"stage": "Stage 4, combined arms. One tank per harvester, the rest infantry. Tanks hit from behind the infantry screen.",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "tank"],
		"money": [1500, 600],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["barracks", 0, [24, 66]], ["hq", 1, [78, 18]]],
			"units": [["harvester", 0, [46, 146]], ["trooper", 0, [46, 139]], ["trooper", 1, [150, 64]]],
		},
		"win": {"type": "destroy_enemy_buildings"},
		"lose": {"type": "no_buildings_left"},
		"hints": [
			"Tanks join a squad with troopers. The officer keeps them together: tanks hit, troopers screen.",
			"Your first attack: pick an officer with his number, then Alt+2. Leave another squad at home.",
			"A damaged vehicle repairs at the War Factory.",
		],
		"par_minutes": 10,
	},
	4: {
		"id": 4,
		"map": "desert",
		"name": "Right Tool",
		"lesson": "Rockets reach further and hit harder per shot. Troopers are cheap bodies. Pick the unit for the job.",
		"stage": "Stage 4, support. Rockets and mortars stand behind the line, best on high ground, and the infantry spot for them.",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "rocket", "tank"],
		"money": [1500, 600],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["barracks", 0, [24, 66]], ["hq", 1, [78, 18]]],
			"units": [["harvester", 0, [46, 146]], ["trooper", 0, [46, 139]], ["rocket", 0, [48, 139]], ["trooper", 1, [150, 64]], ["rocket", 1, [148, 66]]],
		},
		"win": {"type": "destroy_enemy_buildings"},
		"lose": {"type": "no_buildings_left"},
		"hints": [
			"Rocket Troopers reach 15 m, Troopers 11 m, and high ground helps both. Alt+5 sends a squad to a spot.",
			"Several officers now: 1 to 9 and 0 pick them. The first three wait for you, the others find their own work.",
			"Battle Tanks are slow but tough. Rockets and tanks both hurt them; troopers mostly die.",
		],
		"par_minutes": 10,
	},
	5: {
		"id": 5,
		"map": "desert",
		"name": "Hold the Line",
		"lesson": "Enemy raiders hunt your harvesters. Pause (Space) to think, then give orders together. Gun and Popup Turrets are open to you now, same as the enemy.",
		"stage": "Stage 5, under pressure. When the base is hit, build two tanks per harvester and pull the nearest squads in. Drop back after it is calm.",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "rocket", "tank", "turret", "popup"],
		"money": [1500, 600],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["barracks", 0, [24, 66]], ["hq", 1, [78, 18]]],
			"units": [["harvester", 0, [46, 146]], ["trooper", 0, [46, 139]], ["trooper", 0, [48, 139]], ["rocket", 0, [48, 141]], ["trooper", 1, [150, 64]], ["rocket", 1, [148, 66]]],
		},
		"win": {"type": "destroy_enemy_buildings"},
		"lose": {"type": "no_buildings_left"},
		"hints": [
			"Space pauses the game. You can give several orders while paused; they run when you resume.",
			"Enemy raiders go after harvesters. Keep troopers near the crystal field and the refinery.",
			"Shift + right-click queues waypoints. For posts, press { and right-click: A, B, C are worked in order (see the Orders List drill).",
		],
		"par_minutes": 12,
	},
	6: {
		"id": 6,
		"map": "desert",
		"name": "Eyes Out",
		"lesson": "A Scout explores on its own, runs from danger and reports what it finds. Orders still win. A list of posts (key {) sends a squad A, B, C.",
		"stage": "Stage 3, light force and eyes. Scouts find the approach and the weak spot before the army moves. Raiding harvesters comes later (see the Tactics drills).",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "rocket", "tank", "scout", "turret", "popup"],
		"money": [1500, 600],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["barracks", 0, [24, 66]], ["hq", 1, [78, 18]]],
			"units": [["harvester", 0, [46, 146]], ["trooper", 0, [46, 139]], ["trooper", 0, [48, 139]], ["scout", 0, [50, 141]], ["trooper", 1, [150, 64]], ["rocket", 1, [148, 66]]],
		},
		"win": {"type": "destroy_enemy_buildings"},
		"lose": {"type": "no_buildings_left"},
		"hints": [
			"The Scout walks to the parts of the map you have not seen lately. Leave it alone and watch the message log.",
			"A Scout cannot fight. It runs from enemies and goes home to heal when hurt, so it is hard to catch.",
			"Right-click with the Scout selected to send it somewhere yourself; it goes back to exploring a few seconds later.",
		],
		"par_minutes": 12,
	},
	7: {
		"id": 7,
		"name": "Forest Road",
		"lesson": "In the forest you only see what is close. Trees block tanks; the road is the way through.",
		"stage": "Stage 7, take ground. Move a full company forward by the road, keep a home guard and the harvester escorts behind.",
		"map": "forest",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "tank", "turret", "popup", "rocket"],
		"money": [1500, 600],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["barracks", 0, [24, 66]], ["hq", 1, [78, 18]]],
			"units": [["harvester", 0, [46, 146]], ["trooper", 0, [46, 139]], ["trooper", 1, [150, 64]]],
		},
		"win": {"type": "destroy_enemy_buildings"},
		"lose": {"type": "no_buildings_left"},
		"hints": [
			"Trees block every unit. Only the dirt roads go between the bases.",
			"An enemy inside the trees is hidden from you beyond about 10 m. Move a trooper in close to spot it.",
			"Tanks are slow on the roads. Send a few troopers ahead to watch the bends.",
		],
		"par_minutes": 12,
	},
	8: {
		"id": 8,
		"name": "Into the Trees",
		"lesson": "Bunkers hold a corner of the forest. Spies slip into the canopy and show what hides there. Skippable: the same forest map as level 7.",
		"stage": "Stage 8, finish. Hit the economy, then production, then the Command Center, from two directions, and never leave harvesters undefended.",
		"map": "forest",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "tank", "bunker", "spy", "turret", "popup", "rocket"],
		"money": [1500, 600],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["barracks", 0, [24, 66]], ["hq", 1, [78, 18]]],
			"units": [["harvester", 0, [46, 146]], ["trooper", 0, [46, 139]], ["trooper", 0, [48, 139]], ["spy", 0, [50, 141]], ["trooper", 1, [150, 64]]],
		},
		"win": {"type": "destroy_enemy_buildings"},
		"lose": {"type": "no_buildings_left"},
		"hints": [
			"A Bunker holds infantry and shoots from inside the trees. It is slow to build, so place it where the road bends.",
			"A Spy walks into the canopy and reveals what hides there, even Unknowns. It is fragile: keep it away from enemy troopers.",
			"Unknowns warn before they strike. When you see the warning, move your infantry off that patch.",
		],
		"par_minutes": 14,
	},
	9: {
		"id": 9,
		"name": "Crossing the River",
		"lesson": "A river is a wall with gates. Tanks need the bridge, men can take the ferry, and a split company is weak while it crosses.",
		"stage": "Stage 7, take ground, across water. Scout the far bank, cross with a mixed company, keep the harvesters home and the bridge head covered.",
		"map": "river",
		"unlocks": ["power", "refinery", "barracks", "factory", "harvester", "trooper", "tank", "scout", "turret", "popup", "rocket"],
		"money": [1500, 600],
		"start": {
			"buildings": [["hq", 0, [14, 74]], ["power", 0, [20, 75]], ["refinery", 0, [13, 68]], ["barracks", 0, [24, 66]], ["hq", 1, [78, 18]], ["power", 1, [72, 17]], ["barracks", 1, [70, 26]]],
			"units": [["harvester", 0, [46, 146]], ["tank", 0, [44, 139]], ["tank", 0, [48, 139]], ["trooper", 0, [42, 141]], ["trooper", 0, [44, 142]], ["trooper", 0, [46, 142]], ["trooper", 0, [48, 142]], ["scout", 0, [50, 141]], ["trooper", 1, [150, 64]]],
		},
		"win": {"type": "destroy_enemy_buildings"},
		"lose": {"type": "no_buildings_left"},
		"hints": [
			"The river cannot be waded. Every crossing is a choke point: send the Scout over first and see what waits on the far bank.",
			"Tanks and trucks need the bridge. Infantry can also use the ferry, but it carries few and is slow, so a company is split and exposed while it crosses.",
			"Never send a harvester over the river without an escort. Cross in order: infantry to the bridge head, tanks behind, then push on.",
		],
		"par_minutes": 14,
	},
}


# Level picked on the level select screen (hud.gd). 0 = Sandbox (the skirmish map).
# Static, so it survives the scene reload that a pick triggers.
static var chosen := 0
static var chosen_set := false
static var pending_load := ""   # save slot to apply on the first tick after a scene reload (menu Load button)


static func get_level(id: int) -> Dictionary:
	if id >= 101:   # tactics drills (#182) live in drills.gd and are not part of the campaign order
		return preload("res://scripts/drills.gd").get_level(id)
	var lv: Dictionary = LEVELS.get(id, {}).duplicate(true)
	if not lv.is_empty():
		preload("res://scripts/enemy_plans.gd").apply(lv)   # #186: the enemy starts with a real force
	return lv


## The map kind a campaign mission is played on ("desert" / "forest" / "river"): its "map" value.
## Missions 1-6 are desert, 7-8 forest. From mission 9 on the river map is the default (Tim, #183): a mission
## numbered 9 or more with no "map" of its own gets it, so later missions need no extra line. The player can still
## override it per mission (map_choice.gd); MapChoice.BLOCKED greys a combination that cannot work, with the reason.
static func map_of(lv: Dictionary) -> String:
	var m := str(lv.get("map", ""))
	if m in ["desert", "forest", "river"]:
		return m
	var id := int(lv.get("id", 0))
	return "river" if id >= 9 and id < 101 else "desert"


static func ids() -> Array:
	return LEVELS.keys()
