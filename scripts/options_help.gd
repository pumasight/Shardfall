# Shardfall - GPL-3.0-or-later
# Plain-English explanations for every F4 option and every card right-click menu item (#136).
# One table, so the page, the tooltips and the "no undocumented option" test all read the same words.
extends RefCounted

const MK = preload("res://scripts/message_kinds.gd")

## Switch rows (every id in Features.REGISTRY) all have the same three buttons.
const SWITCH_CHOICES := "Auto lets the game decide, Force on / Force off override it."

## Group intro lines shown under each F4 heading.
const GROUP_INTRO := {
	"Pinned": "Options you flip often.",
	"Display": "How the game looks on screen.",
	"Panels and layouts": "Where the information cards sit, and how to put them back.",
	"Gameplay helpers": "Rules and helpers. Each can be switched off if you do not like it. Changes apply from the next game.",
}

## id -> [what it does, default, who it matters to, choices (empty = the switch buttons), cost (may be empty)]
## Keep "what" plain and under ~140 characters: say what you will SEE.
const HELP := {
	# ---- special rows (not in the switch list) ----
	"art_look": ["Picks the look of units. New uses the Canopus models for troopers, tanks, scouts and more.", "classic", "everyone",
		"classic: the original look. new: Canopus models. Only units built after the change use it.", ""],
	"game_feel": ["Strength of camera shake, +$ floats, hit flashes and the selection pulse. Looks only.", "full", "everyone",
		"off: none. light: half strength. full: all of it. Takes effect at once.", ""],
	"map_kind": ["Picks the Skirmish map: Desert, Forest, or Forest + river. Missions pick theirs on the mission page.", "Desert", "everyone",
		"Click to cycle. Desert: open sand. Forest: dense woods with roads. Forest + river: woods with a river to cross.", ""],
	"river_crossing": ["On the river map, picks how units cross: a bridge, ferry rafts, or both.", "Both", "everyone",
		"Click to cycle: Bridge, Ferry, Both. Greyed out unless the map is Forest + river.", ""],
	"water_mode": ["River look on the Forest + river map: full has flowing water, a waterfall, mist, a quiet sound and two small lakes.", "full", "everyone",
		"Click to cycle: full, simple (still water, no mist or sound, for slower computers), off (the old flat blue river). Next game.", "A little graphics time in full."],
	"layout": ["Chooses where the cards sit. Moving a card yourself switches to My layout.", "Default", "everyone",
		"Default: top bar and left panel. Classic: the old right-hand column (next game). My layout: your own positions.", ""],
	"layout_reset": ["Puts the cards back where the chosen layout has them.", "-", "everyone", "A button: click once.", ""],
	"layout_save": ["Remembers where your cards are now as My layout.", "-", "everyone", "A button: click once.", ""],
	"layout_export": ["Writes your layout to a file in your home folder so you can share it.", "-", "everyone", "A button: click once.", ""],
	"reset_panels": ["Puts every dragged card back in the side panel and forgets saved positions.", "-", "everyone", "A button: click once.", ""],
	"show_hidden": ["Brings back every card you hid from its header menu.", "-", "everyone", "A button: click once.", ""],
	"hit_arrow_size": ["Sets the size of the red arrows that show where enemy fire comes from.", "normal", "everyone",
		"Click to cycle: small, normal, big.", ""],
	"label_mode": ["Sets the text next to numbered map rings (suggested positions): all of it, only the best one, or just the numbers.", "all", "everyone",
		"Click to cycle: all, selected (best ring + the one under the mouse), off (numbers only).", ""],
	"msg_colours": ["Colours messages by importance, with a bar and bold text for the urgent ones. Click ? on the MESSAGES header for the key.", "on", "everyone",
		MK.LEGEND_SHORT + " Click to switch on or off; the chips by the ? filter.", ""],
	"voice_on": ["Spoken radio lines for important messages (recorded, with subtitles). Click any message in MESSAGES to hear it, even when off.", "on", "everyone",
		"Click to switch on or off. Text messages never change.", ""],
	"voice_level": ["How chatty the voices are. 0 off, 1 critical, 2 important (default), 3 + reports, 4 + order answers, 5 everything.", "2", "everyone",
		"Slider 0 to 5. Each message has an importance; it is spoken when its importance is at or under the level.", ""],
	"voice_vol": ["Loudness of the voices alone; music and effects stay as they are. Music dips a little while someone speaks.", "80%", "everyone",
		"Slider 0% to 100%.", ""],
	"sfx_master": ["Loudness of the sound effects; F9 mutes all sound. Saved between games.", "100%", "everyone",
		"Slider 0% to 100%. A click plays so you hear the change.", ""],
	"sfx_effects": ["Loudness of sound effects alone (guns, explosions, clicks); voices and music stay as they are.", "100%", "everyone",
		"Slider 0% to 100%. Multiplied with Master volume.", ""],
	"sfx_ambient": ["Loudness of the quiet wind bed under the game; 0 turns it off. Buttons also make a faint sound when you point at them.", "50%", "everyone",
		"Slider 0% to 100%. Multiplied with Master volume.", ""],
	"cap_scope": ["Picks what a screenshot (Print Screen) shows: the whole screen with its cards, or the game view alone.", "whole", "everyone",
		"Click to cycle: whole (everything), game (the cards are hidden for one frame while the picture is taken).", ""],
	"cap_quality": ["Picks the quality of recorded movies (Scroll Lock). Low makes smaller files.", "normal", "everyone",
		"Click to cycle: normal, low.", "A little processor time while recording."],
	"cap_size": ["Picks the size of recorded movies: scaled down to 720p, or the same size as the window.", "720p", "everyone",
		"Click to cycle: 720p, native. Native files are bigger.", ""],
	"cap_limit": ["Stops a movie by itself after this many minutes, so a forgotten recording cannot fill the disk.", "10 min", "everyone",
		"Click to cycle: 5, 10, 30, 60 minutes. Recording also stops if under 2 GB of disk is free.", ""],
	"cap_audio": ["Adds the game sound to recorded movies when the computer allows it. Off by default.", "off", "everyone",
		"Click to switch on or off. Needs ffmpeg and PulseAudio or PipeWire; without them the movie has no sound.", ""],
	"brightness": ["Makes the 3D view darker or brighter. Cards and text do not change. Also in the Esc menu.", "100%", "everyone",
		"Slider 50% to 130%. 100% is already tuned down for the new sand look. Reset puts it back.", ""],
	"contrast": ["Makes light and dark parts of the 3D view differ more or less.", "100%", "everyone",
		"Slider 80% to 130%. Reset (under Brightness) puts both back.", ""],
	"display_reset": ["Puts brightness and contrast back to 100%.", "-", "everyone", "A button: click once.", ""],
	"preset": ["One click sets many switches at once. Shows Custom after you change one by hand.", "standard", "everyone",
		"classic: original rules only. standard: the core game. chaos: everything built, events high.", ""],

	# ---- switch rows ----
	"popup_weapons": ["Lets you build a turret that stays hidden until an enemy comes close.", "on", "everyone", "", ""],
	"air_scout": ["Adds a fast flying scout that sees far but cannot fight.", "on", "everyone", "", ""],
	"news_delay": ["The enemy hears of your new tech late and vaguely, not at once.", "on", "everyone", "", ""],
	"glow": ["Soft bloom around bright things (explosions, crystals). Switch off if you see random white flashes. Applies from the next game.", "on", "everyone", "", ""],
	"flash_cues": ["A very short white flash on a unit when it is hit. Off by default (no flashing).", "off", "everyone", "", ""],
	"power_bar_status": ["Always shows the power bar on the STATUS card. Off: power is on each Power Plant hover tag; the card warns only when short.", "off", "everyone", "", ""],
	"fatigue": ["In a long war, income slowly shrinks for both sides so stalemates do not last forever.", "on", "everyone", "", ""],
	"bldpanel": ["Clicking a building shows its own small command card.", "on", "everyone", "", ""],
	"squadpanel": ["Shows a card with your squad leader's name, mood and orders.", "on", "everyone", "", ""],
	"squad_roles": ["Squads can take roles such as guard or raid, and act to fit them.", "on", "everyone", "", ""],
	"point_man": ["When raiders run, your officers stop at the edge of the base and send one man to look. If he is hit, all pull back.", "on", "you", "", "Squads you gave an order do what you said."],
	"officers_lead": ["Squads 1-3 guard the base until you order them. Later ones pick their own jobs but never attack. Enter hands a squad back.", "on", "you", "", ""],
	"squad_leaders": ["Squad leaders speak up and ask for support when they are in trouble.", "on", "everyone", "", ""],
	"suicide_bomber": ["Adds a cheap fast unit that blows itself up on a target.", "on", "everyone", "", ""],
	"artillery": ["Adds the Mortar Crawler: long range, arcing shells, weak up close.", "on", "everyone", "", ""],
	"medic": ["Adds a Medic that heals nearby infantry, but not vehicles.", "on", "everyone", "", ""],
	"ranged_counters": ["Units shot by something out of reach charge it if seen, or step out of the line of fire.", "on", "everyone", "", ""],
	"spot_hints": ["While placing a defence, glowing spots show good places to put it.", "on", "everyone", "", ""],
	"music": ["Plays background music during the game.", "on", "everyone", "", ""],
	"hit_arcs": ["Red arrows at your units show which way enemy fire comes from.", "on", "everyone", "", ""],
	"sensor": ["Adds the Sensor Drone: sees far, cannot fight, shares what it sees with all your units.", "on", "everyone", "", ""],
	"sensor_beam": ["Draws a slowly turning beam around deployed sensors, so you see their reach.", "on", "everyone", "", "A little extra drawing."],
	"ieds": ["Lets a side lay hidden mines near its base that hurt enemies who step on them.", "on", "everyone", "", ""],
	"sniper": ["Adds the Sniper: very long range, fragile, picks off infantry.", "on", "everyone", "", ""],
	"harvester_routing": ["Harvesters spread over crystal fields, avoid fields with enemy fighters near, and use the least busy refinery.", "on", "everyone", "", ""],
	"harvester_scrap": ["Harvesters also pick up wrecks and building rubble when no crystal run is better.", "on", "everyone", "", ""],
	"hunter_killer": ["Adds the Hunter Skimmer: a fast raider that hunts sensors, medics, artillery and harvesters on its own.", "on", "everyone", "", ""],
	"lure": ["Adds a decoy that enemy units chase instead of your real ones.", "on", "everyone", "", ""],
	"canopy": ["Puts tree cover over some old roads, hiding units on them from above.", "on", "everyone", "", ""],
	"bunkers": ["Lets you build bunkers that shelter infantry and shoot from cover.", "on", "everyone", "", ""],
	"spies": ["Adds the Spy: slips into an enemy base to reveal what is there.", "on", "everyone", "", ""],
	"auto_spies": ["New Spies walk off to scout by themselves instead of waiting at the factory.", "on", "everyone", "", ""],
	"auto_scouts": ["New scouts walk off to explore by themselves instead of waiting at the factory.", "on", "everyone", "", ""],
	"prisoners": ["A badly beaten, outnumbered squad may surrender and be held as prisoners.", "with stories", "everyone", "", ""],
	"idle_assign": ["Units left idle get a reminder, and later a simple defensive job.", "on", "everyone", "", ""],
	"playtest": ["Adds the testers' checklist card (F10) for marking what works or is broken.", "on", "testers", "", ""],
	"breakthrough": ["Now and then one side gets a locked unit early for a few minutes.", "chaos only", "everyone", "", ""],
	"events": ["Random events happen during a game, such as airdrops of credits. Presets set how often.", "chaos only", "everyone", "", ""],
	"allegations": ["The other side may claim you mistreat prisoners (true or false). Small, fading effects; you can reply or the staff does.", "with stories", "everyone", "", "The truth of each claim is shown only in the recap."],
	"conscience": ["Your choices (prisoners, truces, honesty, care of troops) are scored in the recap. It never changes play.", "with stories", "everyone", "", "A mirror, not a punishment. The enemy gets a score too. Never shown during play."],
	"officer_conscience": ["Each officer has a moral leaning (Humane, Pragmatic, Ruthless). Decisions they agree with raise their trust, ones they dislike lower it.", "with stories", "everyone", "", "Disliked orders are delayed, leadership and morale drop, Strike may be refused once. A long-troubled officer may quit or desert (rare)."],
	"reputation": ["Your campaign record nudges enemy surrender willingness a little (humane = more, ruthless = less).", "off", "everyone", "", "Off until Tim says so. Small and capped; savage play still has real tactical gains."],
	"choicepoints": ["Campaign levels 2, 3, 7 and 8 offer a short decision (press 1-3; option 1 after 30 s). Savage pays now, humane earns record.", "with stories", "everyone", "", "Never in Sandbox, tests or AI-vs-AI games."],
	"director": ["If one side is far ahead for 2 minutes, the side behind gets help. Same for you and the enemy, always announced.", "on", "everyone", "", "Help is a few units, credits, or blight on the leader's shard field. Off in tutorials and on Hard."],
	"director_strong": ["Makes the comeback help bigger and start sooner. Needs the game director on.", "off", "everyone", "", ""],
	"unknowns": ["Strange things live in the forest and surprise units that wander in.", "chaos only", "everyone", "", ""],
	"roads": ["Lets you pay to build roads. Units move faster on them.", "on", "everyone", "", ""],
	"levelling": ["Tanks and mortars in numbers can shell a plateau cliff until a new way up opens. Defenders can stop them.", "on", "everyone", "", ""],
	"highground": ["Adds plateaus (hills with one ramp). Units on top see farther, shoot farther and take less damage. Takes effect in a new game.", "on", "everyone", "", ""],
	"high_ground_view": ["Shows who stands on high ground: a ^ over the unit, a line on its card, a hover line on the hill, and a tag when height cuts a shot.", "on", "everyone", "", "Display only."],
	"shroud": ["Ground you have not seen stays dark, and the dark returns when you leave.", "on", "everyone", "", "A little slower on weak computers."],
	"title_screen": ["Shows a title screen with the world drifting behind it when the game starts.", "on", "everyone", "", "Never shown in tests or replays."],
	"briefing_screen": ["Shows the mission goal and lesson on a short screen when a mission starts. Enter begins.", "on", "everyone", "", "Never shown in tests or replays."],
	"tutorial_guide": ["Mission 1 shows arrows on what to click, one step at a time. Esc skips it; it shows once.", "on", "everyone", "", "Never shown in tests or replays."],
	"contextual_tips": ["Short one-line tips appear the first time they matter, then never again. All tips are listed in F1.", "on", "everyone", "", ""],
	"mission_memory": ["Remembers speed and layout separately for each mission.", "off", "everyone", "",
		"Off by default so a new mission always starts the same way."],
	"slow_for_fights": ["When the game runs faster than 1x, drops to normal speed the first time your units are hit, an alert comes in or an enemy appears.", "on", "everyone", "",
		"On by default; switch it off here. Slow motion is never changed."],
	"battle_exact": ["The BATTLE card uses real enemy numbers, even for things you have not seen.", "off", "testers", "",
		"Off by default because it shows what fog should hide."],
	"new_layout": ["Uses the newer layout with a top bar and a left panel instead of the old right column.", "on", "everyone", "", ""],
	"leader_auto": ["If you ignore a leader's request for long enough, the leader acts on their own.", "on", "everyone", "", ""],
	"reactive_move": ["A unit on a move order that gets shot stops, fights back, then carries on moving.", "on", "everyone", "", ""],
	"protect_harvesters": ["Idle soldiers you have not ordered go and guard your harvesters first, while the base keeps a few men. Your own orders always win.", "on", "everyone", "", "Same rule for the enemy."],
	"reinforce": ["Spare men gather behind the thinnest forward squad and go in together. The base fills last, unless it is under attack.", "on", "everyone", "", "Same rule for the enemy. Squads marked Alone on purpose are skipped."],
	"mixed_companies": ["Tank squads walk with about one infantryman per tank, who screens them. At most 7 infantry per squad. Off = by class.", "on", "everyone", "", "Same rule for the enemy. Your own orders win."],
	"ai_orders": ["When a harvester or building is attacked, defenders go there, then hold the spot until it is clear (the same orders list you can use).", "on", "everyone", "", "Enemy side only for now (the staff does not use it)."],
	"hill_garrison": ["A few free soldiers guard hills that overlook your base and crystals, help if attacked and retake it. Your orders win.", "on", "everyone", "", "Same rule for the enemy. Needs a map with hills."],
	"squad_reinforce": ["A squad under attack that you do not answer for 10 seconds gets help from free squads nearby. The base guard stays.", "on", "everyone", "", "Same rule for the enemy. Your own orders always win."],
	"click_squad": ["Clicking a soldier selects its whole squad. Off: a click selects one unit. Alt+click always selects one unit.", "on", "everyone", "", "Harvesters and units without a squad always select alone."],
	"crystal_bars": ["A coloured bar above each crystal field: how much is left (blue, yellow, orange, red). Hover a field for numbers.", "on", "everyone", "", "Display only."],
	"squad_view": ["Rings where an officer gathers a squad, leader star and lines for a selected squad, and log lines when squads form.", "on", "everyone", "", "Display only."],
	"groups_ui": ["Shows a small flag over each numbered group and a bar listing the groups.", "on", "everyone", "", ""],
	"away": ["F6 hands your base to the staff while you step away, and pauses if trouble hits.", "on", "everyone", "", ""],
	"patrol": ["Lets you order a unit to walk a route back and forth, fighting enemies it meets.", "on", "everyone", "", ""],
	"guard": ["Lets you order a unit to guard a friendly unit or building.", "on", "everyone", "", ""],
	"autorepair": ["Damaged buildings and units mend slowly on their own when no enemy is near.", "on", "everyone", "", ""],
	"repeat": ["Lets a build button repeat, so the same unit is made again and again.", "on", "everyone", "", ""],
	"daynight": ["Day turns to night and back; units see less in the dark.", "off", "everyone", "", ""],
	"heavy_fog": ["Heavy fog may come with the weather; ground units then see far less.", "off", "everyone", "", "Needs the weather switch."],
	"phantom": ["At night a unit may freeze for a few seconds, hearing something. Harmless.", "chaos only", "everyone", "", "Needs the day and night switch."],
	"recap": ["Writes a short recap file and shows a recap panel after each game.", "on", "everyone", "", ""],
	"enemy_squads": ["The enemy leads through officers like you do: whole squads attack, raid and defend. Off = it sends single men.", "on", "everyone", "", ""],
	"officer_keys": ["1-9 and 0 pick officers 1-10, tap twice to go there. Off = the keys hold groups you make yourself with Ctrl+number.", "on", "everyone", "1-9, 0", ""],
	"officer_stories": ["Officers have a conscience, beaten squads may surrender, and both sides make claims about it. Praise and Reprimand too.", "off", "everyone", "", "One switch for the story side of the game. Chaos turns it on."],
	"auto_turrets": ["Gun and Popup Turrets are built for you, one at a time, where the base is least covered. Up to 6.", "off", "you", "", "Uses your credits, but always leaves 600, and only spare power. A trial."],
	"one_commander": ["You lead the first squad. The others guard, scout ahead, refill, and join when your squad attacks near them.", "off", "you", "", "A trial. Off = squads 1-3 wait for you."],
	"officer_grades": ["After a mission the staff suggests a grade for each officer and you decide. A trial: no effect yet.", "on", "everyone", "", ""],
	"supply": ["Fighters run low on ammo far from base and fire slower. From level 5. Unfinished: no trucks yet.", "off", "everyone", "", ""],
	"rank": ["Units that survive battles are promoted and get tougher.", "on", "everyone", "", ""],
	"morale": ["Army morale rises with wins and falls with losses; shaken troops fight worse and may rout; running men take 50% more damage.", "on", "everyone", "", ""],
	"illness": ["Troops can fall ill and fight worse for a while.", "chaos only", "everyone", "", ""],
	"surprise": ["Now and then an enemy wave hits your least-watched building instead of the nearest.", "on", "everyone", "", ""],
}

## Card right-click menu: label (as shown) -> what it does. Order matches the menu items in hud.gd.
const CARD_MENU := [
	["Reset position and look", "Puts this card back in place with normal size and see-through level."],
	["Opacity 100%", "Makes this card solid."],
	["Opacity 75%", "Makes this card a little see-through."],
	["Opacity 50%", "Makes this card half see-through."],
	["Opacity 25%", "Makes this card very see-through, so you see the map behind."],
	["Hide (F4 > Show hidden panels)", "Hides this card. Bring it back from the F4 page."],
	["Scale contents with panel", "When you resize the card, its text and buttons grow or shrink with it."],
	["Dock in side panel / Float", "Docked: sits in the side panel. Float: you can drag it anywhere."],
	["Fit to contents", "Shrinks the card to just fit what is inside."],
	["Keep expanded (pin)", "The message log stays open instead of folding away."],
	["Hover to expand", "Folded cards open when the mouse rests on their header."],
]

## Entries that live in feature modules (scripts/features/) are merged in here.
const Registry = preload("res://scripts/features/registry.gd")
const PLACEHOLDERS := ["todo", "tbd", "lorem", "xxx", "???", "fixme", "placeholder"]
const JARGON := ["tick", "hash", "seed", "rng", "sim "]


## One explanation line for the F4 page, e.g. "Art look: ... Choices: ... Default: classic."
static func all_help() -> Dictionary:
	var d: Dictionary = HELP.duplicate()
	d.merge(Registry.help_lines())
	return d


static func line(id: String) -> String:
	var all := all_help()
	if not all.has(id):
		return ""
	var h: Array = all[id]
	var s: String = h[0]
	s += " " + (h[3] if h[3] != "" else SWITCH_CHOICES)
	if h[1] != "-":
		s += " Default: %s." % h[1]
	if h[4] != "":
		s += " " + h[4]
	if h[2] == "testers":
		s += " Mostly for testers."
	return s


## Short text for a tooltip (what it does + default).
static func tip(id: String) -> String:
	var all := all_help()
	if not all.has(id):
		return ""
	var h: Array = all[id]
	return h[0] + ("" if h[1] == "-" else " (default: %s)" % h[1])


## What the card menu item at this position does.
static func card_tip(index: int) -> String:
	return CARD_MENU[index][1] if index >= 0 and index < CARD_MENU.size() else ""


static func card_labels() -> Array:
	var out := []
	for c in CARD_MENU:
		out.append(c[0])
	return out


## Problems found in the table (empty = fine). `ids` are the option ids the F4 page really shows.
static func problems(ids: Array) -> Array:
	var out := []
	var all := all_help()
	for id in ids:
		if not all.has(id):
			out.append("no help for option '%s'" % id)
	for id in all:
		var h: Array = all[id]
		if h.size() != 5:
			out.append("'%s': entry must have 5 parts" % id)
			continue
		if not (id in ids) and id != "":
			out.append("'%s': help for an option that is not on the page" % id)
		var txt := ("%s %s %s" % [h[0], h[3], h[4]]).to_lower()
		if str(h[0]).length() < 20 or str(h[0]).length() > 140:
			out.append("'%s': 'what' must be 20-140 characters (is %d)" % [id, str(h[0]).length()])
		for p in PLACEHOLDERS:
			if txt.contains(p):
				out.append("'%s': placeholder text '%s'" % [id, p])
		for j in JARGON:
			if txt.contains(j):
				out.append("'%s': jargon '%s'" % [id, j.strip_edges()])
		if str(h[4]).length() > 140:
			out.append("'%s': cost text too long" % id)
	for g in ["Pinned", "Display", "Panels and layouts", "Gameplay helpers"]:
		if str(GROUP_INTRO.get(g, "")).length() < 10:
			out.append("group '%s' has no intro" % g)
	for i in CARD_MENU.size():
		if str(CARD_MENU[i][1]).length() < 15:
			out.append("card menu item '%s' has no help" % CARD_MENU[i][0])
	return out
