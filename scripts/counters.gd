# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #26: the counter matrix. One table of tactics -> what beats it -> why, plus a check that every
## unit and building has a counter hint. reports/counters.md is written from markdown() (SHARDFALL_TEST=counters).
## Rule: every tactic needs at least TWO different answers the player can find and afford.

# [tactic, answers (2+ items), why]
const TACTICS := [
	["Trooper rush", ["Gun Turret or Bunker", "Tanks and Raider Buggies in the open", "Mortar splash on the clump"], "Rifles barely scratch vehicles and buildings; clumped infantry take splash."],
	["Rocket Trooper mass", ["Rifle Troopers and Snipers up close", "Raider Buggies", "Mortar splash"], "Rockets are slow and weak against infantry, so close the distance."],
	["Tank push", ["Rocket Troopers", "Hunter Skimmers and Rockets on its flank", "Turrets on high ground"], "Armour is strong against rifles but cracks under rockets."],
	["Raider Buggy raid on harvesters", ["A Turret or Bunker by the crystal field", "Tanks kept near the refinery", "Hunter Skimmer of your own"], "Buggies are fast but fragile; any real gun wins once they are in range."],
	["Mortar siege", ["Raider Buggies and Hunter Skimmers closing in", "Kill the Sensor Drone that spots for it", "Counter-mortars", "Stay out of sight (fog, forest)"], "A mortar is blind up close and needs a spotter."],
	["Sensor Drone spotting", ["Hunter Skimmer", "Any fast unit or Sniper", "Fight in forest or out of its sight"], "It is unarmed, fragile and the only thing that makes mortars effective."],
	["Sniper line", ["Tanks and Buggies (snipers barely hurt vehicles)", "Mortar splash", "Rushing it: helpless up close"], "Snipers only hurt infantry and cannot fire inside minimum range."],
	["Hidden IED field", ["Sensor Drone or Scout reveals it", "Move vehicles first, infantry behind", "Pick another route or shoot at range"], "Mines are invisible to the enemy but a spotter sees them. Cap per team."],
	["Popup Turret ambush", ["Sensor Drone spots it", "Mortars and Rockets outrange it", "Air Scout looks before you advance"], "It stays hidden until you are close, then is cheap and fragile."],
	["Bunker or Turret fort", ["Mortars (outrange)", "Suicide Bomber", "Hunter Skimmer hits what is behind it", "Attack another side"], "Static guns cannot move; artillery and bombers out-trade them. One Bunker per phase per side."],
	["High ground", ["Mortar fire (ignores the cover bonus)", "Go around: take another hill", "Sensor or Air Scout so you are not shot blind"], "Units on a hill see farther, shoot farther and take less direct fire, but splash ignores that."],
	["Forest cover", ["Sensor Drone sees into forest", "Mortar splash", "Wait for them to come out"], "Units in trees are seen only from close; they cannot see far either."],
	["Hunter Skimmer raid", ["Guard what it hunts (sensors, medics, mortars, harvesters)", "Turrets and tanks kill it", "Keep a Rocket Trooper near the harvesters"], "Fast and fragile; rockets are weak against armour."],
	["Scout rush for information", ["Any armed unit that notices it (it is seen only when close)", "Keep a Sensor of your own", "Do not care: scouts do not fight"], "Information alone wins nothing; it only helps the other tactics."],
	["Lure kiting", ["Ignore it and hold targets", "Stay on high ground", "Kill it fast with a Buggy"], "Units chase it only if they can see it; a disciplined squad stays put."],
	["Suicide Bomber", ["Spread out and use Snipers", "Kill it at range (it is fragile)", "Keep fewer clumped troops"], "Its blast hurts everything near it, including friends."],
	["Medic ball", ["Mortar splash and Bombers", "Hunter Skimmer kills the medics first", "Tanks (medics do not heal vehicles)"], "Heals infantry only, very fragile, two medics max per patient."],
	["Spy mapping", ["Kill it before it reaches the Command Center", "Nothing is lost if it maps: it only shows ghosts of buildings", "Keep an armed unit at the entrance"], "It is one use, endgame only, and gives information not damage."],
	["Harvester raid by the AI", ["Rebuild: harvesters are your income, keep two", "Guards at the field", "Scout the approach with sensors"], "Economy hits are the real danger; guard the field."],
	["Breakthrough surprise (the other side gets new units early)", ["Scout and sensors to see them first", "Keep a mixed army", "Turrets at the front"], "Early tech is a gamble; a mixed army beats it."],
	["War fatigue (long games)", ["Win a fight to lift morale", "Keep units alive and ranked", "Take objectives"], "It nudges both sides toward action."],
	["Commander AI or Staff on Auto", ["Take over a squad yourself", "Change doctrine and orders", "Pause and override"], "The player's orders always win and can be locked."],
]

# What a plain unit/building adds when no hint is written (weapon strength from G.DAMAGE is shown by hud.gd).
static func problems() -> Array:
	var out: Array = []
	for k in G.UNITS:
		if str(G.UNITS[k].get("hint", "")).strip_edges() == "":
			out.append("unit %s has no hint" % k)
	for k in G.BUILDINGS:
		if k == "hq":
			continue
		if str(G.BUILDINGS[k].get("hint", "")).strip_edges() == "":
			out.append("building %s has no hint" % k)
	for t in TACTICS:
		if t[1].size() < 2:
			out.append("tactic '%s' has fewer than two answers" % t[0])
	return out


static func markdown() -> String:
	var s := "# Shardfall counter matrix\n\nEvery tactic has at least two answers. Generated by SHARDFALL_TEST=counters from scripts/counters.gd and the hint text in scripts/g.gd.\n\n"
	s += "| Tactic | What beats it | Why |\n|---|---|---|\n"
	for t in TACTICS:
		s += "| %s | %s | %s |\n" % [t[0], "; ".join(t[1]), t[2]]
	s += "\n## Units\n\n"
	for k in G.UNIT_ORDER:
		s += "- **%s**: %s\n" % [G.UNITS[k]["name"], G.UNITS[k].get("hint", "")]
	s += "\n## Buildings\n\n"
	for k in G.BUILD_ORDER:
		s += "- **%s**: %s\n" % [G.BUILDINGS[k]["name"], G.BUILDINGS[k].get("hint", "")]
	return s
