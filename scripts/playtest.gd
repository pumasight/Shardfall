# Shardfall - GPL-3.0-or-later
extends RefCounted
## Playtest checklist (Job change #79): a list of "things to try" for the features built so far, with saved
## results and a Markdown export that the job reads at the start of each session.
## This file holds the table, the saved results (user://playtest.json) and the export. The F9 panel is separate.
## Each entry: id (unique), title, how (what to do), expect (what you should see), commit (job change tag).

const ITEMS := [
	{"id": "officers93e", "title": "Officers: bonds, burden, new officers, saves", "commit": "#93e",
		"how": "1) Sandbox, F4 Reputation on. Make two squads' officers Close (same leaning) and break a truce (F7): a troubled officer is steadied by a Close partner (trust/confidence creep up instead of down). 2) Let an officer leave: the replacement's leaning follows your campaign record (humane record, more Humane). 3) Press F5, reload: Bonds lines and the leave cooldown are kept. 4) Open the recap (F11) Officers section.",
		"expect": "Close partners soften a troubled officer; replacement leanings lean with your record when Reputation is on and are unchanged when off; bonds survive a save."},
	{"id": "conscience92b", "title": "Campaign decisions and your record", "commit": "#92b",
		"how": "1) Start level 3 from the level select. At about 3 min a DECISION message appears with options 1-3: press 2 or 3 (or wait 30 s for option 1). 2) Open the Command Center info box: a Record line shows Humanity / Integrity / Care. 3) Finish the level: the scoreboard shows the Record and a Campaign record line. 4) F4 > Reputation (off by default): switch on and play another level.",
		"expect": "Savage options pay credits now and lower the record; humane ones cost a little and raise it. The recap (F11) explains each. Reputation off changes nothing in play."},
	{"id": "helpreadable", "title": "F1 help is readable and matches the keys", "commit": "job",
		"how": "1) Press F1: a QUICK START block, then SELECTING, ORDERS, GROUPS AND SQUADS on the left and the rest on the right. 2) Scroll with the mouse wheel if the panel is cut off. 3) Press F1 again to hide it. 4) Rebind one key in the Esc menu > Controls (e.g. Guard), press F1 again: the guard line shows the new key.",
		"expect": "Each key is in one line, the key column is bold and aligned, no line is cut off, and the rebound key shows in F1 too."},
	{"id": "modefeedback", "title": "Click-mode feedback (banner, success and failure lines)", "commit": "job",
		"how": "1) Select 2 tanks, press A: a banner appears at the top (GUARD - click a friendly unit...), cursor becomes a cross. 2) Press A with nothing selected: red line says Select units first, then press A. 3) Select a harvester only, press A: red line says harvesters cannot guard. 4) Select a tank, press A, click empty ground: red reason under the banner, mode stays on. 5) Click a friendly trooper: green line Guarding ... with 1 units, a line flashes from the tank to the trooper, the banner goes away.",
		"expect": "Every click-mode shows its banner; each failure says why and keeps the mode; success clears the mode and shows the green line for about 3 s."},
	{"id": "quit74", "title": "Quit game (start screen, Esc menu, Ctrl+Q, window X)", "commit": "fix",
		"how": "1) On the start screen click 'Quit game'. 2) Start a level, play 1 minute, press Esc, click 'Quit game' in the menu: expect a 'Quit? Unsaved progress will be lost.' box; Cancel returns to the game. 3) Press Ctrl+Q: same box. 4) Press F5 to save, then Ctrl+Q: no box, the game closes. 5) Close the window with its X during a game: the same box.",
		"expect": "Quit closes the program with no hang. The box appears only during an unsaved game. Save and quit saves first. Nothing else changes."},
	{"id": "illness86", "title": "Illness: green + on sick troopers", "commit": "#86",
		"how": "Play past 5 min with crystal events on (SHARDFALL_EVENTS=high or the events setting). When a 'Fever in <squad>' message shows, look for green '+' marks over a few troopers.",
		"expect": "Only the sick troopers get a green '+', the squad panel says 'SICK: N', and the marks go away when they recover (about a minute and a half at most)."},
	{"id": "illness86b", "title": "Sick squad pulls back", "commit": "#86 slice 5",
		"how": "Let a Careful or Cautious squad (squad panel: authority Cautious) get two or more sick members while it stands in the field. Then watch the squad.",
		"expect": "The squad walks back to the nearest of your buildings, the message says 'N sick, pulling back to base', and the last decision reads 'withdrew: fever'. A Bold squad keeps its position."},
	{"id": "recap88", "title": "Game recap (F11)", "commit": "#88",
		"how": "Finish a game (win or lose). Press F11 on the end screen, then F11 again to hide it. Check the recap file in the recaps folder.",
		"expect": "The panel lists the seed, the result, losses and a timeline with mm:ss times. The file has the same text. With the recap feature off in the Features list, no file and no panel."},
	{"id": "idle74", "title": "Idle units: reminder, then assign", "commit": "#74",
		"how": "Leave 2-3 troopers at the base with no orders. Wait about 45 s, then press '.'.",
		"expect": "A message says idle units are waiting. '.' selects them. About 60 s later they move to the front of the HQ."},
	{"id": "truce73", "title": "Truce / war frame", "commit": "#73",
		"how": "Start a game and watch the screen edge. Wait for the first truce (4-8 min).",
		"expect": "The frame is red and solid at war. In a truce it turns green and dashed, with one flash. M hides it."},
	{"id": "groups72", "title": "Control groups and flags", "commit": "#72",
		"how": "In options (F4) switch \"Number keys pick officers\" off. Select 3 troopers and press Ctrl+1. Give a move order. Press C.",
		"expect": "'Group 1 set (3 units)'. Each unit shows a numbered flag. The bottom-left bar shows 'moving'. C hides the flags."},
	{"id": "reactive71", "title": "Reactive move", "commit": "#71",
		"how": "Move a trooper and let an enemy shoot it while it walks.",
		"expect": "It turns to fight, then goes back to its old goal after the fight."},
	{"id": "waypoints71", "title": "Waypoint route dots", "commit": "#71",
		"how": "Select a unit. Shift+right-click 2-3 spots. Then press X.",
		"expect": "Numbered dots 1, 2, 3 show the route. X clears the dots after the current leg."},
	{"id": "patrol82", "title": "Patrol route", "commit": "#82",
		"how": "Select 2-3 troopers. Press Comma, click 3 spots, right-click. Park an enemy near the route.",
		"expect": "Dots P1-P3 and a loop line show. Units walk the loop, attack enemies they meet, then go back to the route. Stop (X) ends the patrol."},
	{"id": "guard83", "title": "Guard a unit or building", "commit": "#83",
		"how": "Select a trooper. Press A, then click a friendly harvester (or your HQ). Let an enemy come close.",
		"expect": "The trooper follows the harvester within a few metres and fights what comes near. If the harvester dies, the trooper stops and waits. Guarding the HQ keeps it beside the HQ."},
	{"id": "levels", "title": "Level start by key", "commit": "levels",
		"how": "Start the game with SHARDFALL_LEVEL=1 in the environment.",
		"expect": "Level 1 starts with one base, one harvester and two troopers."},
	{"id": "highground", "title": "High-ground hill", "commit": "highground",
		"how": "Start with SHARDFALL_HILL=1. Put troopers on the hill and enemies below.",
		"expect": "The units on top shoot and see a bit further than the ones below."},
	{"id": "retreat10", "title": "Squad retreat", "commit": "#10",
		"how": "Select a squad, press H (hold), and let one trooper get low while an enemy is near.",
		"expect": "The wounded trooper pulls back."},
	{"id": "cover11", "title": "Squad cover", "commit": "#11",
		"how": "Select 2+ troopers and a tank. Press H near a spot where an enemy is 10-15 m away.",
		"expect": "The troopers move behind the tank or a building."},
	{"id": "autopilot37", "title": "Autopilot", "commit": "#37",
		"how": "Turn on autopilot from the F1 help and watch for a few minutes.",
		"expect": "The AI keeps the economy and the squads running. Esc takes control back."},
	{"id": "repeat84", "title": "Repeat production", "commit": "#84",
		"how": "Queue a trooper at the barracks, select the barracks, press ] (repeat). Let it finish a few.",
		"expect": "Each finished trooper is replaced automatically. Empty credits show 'repeat paused: no credits'. ] again turns it off."},
	{"id": "doctrine", "title": "Doctrine presets", "commit": "#35",
		"how": "Open the staff panel and pick a doctrine preset (Economy, Defence, Offence).",
		"expect": "The staff changes what it builds first, and it says why."},
	{"id": "weather81", "title": "Day, night and weather", "commit": "#81",
		"how": "Start a skirmish and wait about 4 game minutes. Watch the small line under the idle count.",
		"expect": "It reads e.g. 'Day - Clear'. A forecast message comes 20-40 s before rain or fog; in fog your ground units see much less."},
	{"id": "features", "title": "Feature switches (F4)", "commit": "#53",
		"how": "Press F4. Set 'Suicide bomber' to Force off. Restart the game (R).",
		"expect": "The bomber button is gone. Hovering a row shows the last verdict."},
	{"id": "edgescroll98", "title": "Edge scroll: the map scrolls when the mouse touches the edge", "commit": "#98",
		"how": "Press M, then use 'Edge scroll', 'Edge band' and 'Edge speed' (cycle each). Move the mouse to the top edge of the window and hold it there, then to the right edge.",
		"expect": "The map moves north when the cursor touches the top edge, east at the right edge, in a window and in fullscreen. Off = no movement. Band 48 px reacts from farther away. Speed changes how fast it moves."},
]

var dir := "user://"            # where playtest.json is kept
var export_dir := ""             # "" = the project's reports folder
var results := {}                # id -> {"tried": bool, "result": "", "note": ""}

## Returns a list of problems in the table (empty = valid).
func validate() -> Array:
	var problems: Array = []
	var seen := {}
	for it in ITEMS:
		var id: String = it.get("id", "")
		if id == "" or seen.has(id):
			problems.append("bad or duplicate id '%s'" % id)
		seen[id] = true
		for key in ["title", "how", "expect", "commit"]:
			if str(it.get(key, "")) == "":
				problems.append("%s has no %s" % [id, key])
	return problems

func mark_tried(id: String) -> void:
	var r: Dictionary = results.get(id, {"tried": false, "result": "", "note": ""})
	r["tried"] = true
	results[id] = r

func set_result(id: String, result: String, note: String = "") -> void:
	var r: Dictionary = results.get(id, {"tried": false, "result": "", "note": ""})
	r["tried"] = true
	r["result"] = result   # "works", "broken" or "" (not decided)
	r["note"] = note
	results[id] = r

func untested_ids() -> Array:
	var out: Array = []
	for it in ITEMS:
		if not results.get(it.id, {}).get("tried", false):
			out.append(it.id)
	return out

func save_results() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("playtest.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(results, "\t"))

func load_results() -> void:
	results = {}
	var path := dir.path_join("playtest.json")
	if not FileAccess.file_exists(path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		results = parsed

## Writes reports/playtest-<date>.md: broken items with notes first, then untested ones. Returns the file path.
func export_md(target_dir: String = "") -> String:
	var out_dir := target_dir if target_dir != "" else (export_dir if export_dir != "" else ProjectSettings.globalize_path("res://reports"))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := out_dir.path_join("playtest-%s.md" % Time.get_date_string_from_system())
	var lines: Array = ["# Playtest report %s" % Time.get_date_string_from_system(), "", "## BROKEN"]
	var any_broken := false
	for it in ITEMS:
		var r: Dictionary = results.get(it.id, {})
		if r.get("result", "") == "broken":
			any_broken = true
			lines.append("- %s (%s): %s" % [it.id, it.title, r.get("note", "")])
	if not any_broken:
		lines.append("- none")
	lines.append("")
	lines.append("## Untested")
	for id in untested_ids():
		lines.append("- %s" % id)
	lines.append("")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string("\n".join(lines))
	return path
