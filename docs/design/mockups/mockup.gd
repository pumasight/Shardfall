# Shardfall - GPL-3.0-or-later
## Design mock-up renderer for docs/design/CARDS-AND-UPGRADES.md (job #192). NOT part of the game.
## Run: tools/offscreen.sh godot --path . -s res://docs/design/mockups/mockup.gd   (writes the PNGs next to this file)
extends SceneTree

const BG := Color("1d1b1a")
const PANEL := Color("2b2926")
const EDGE := Color("555555")
const TXT := Color("e6e1d6")
const DIM := Color("999999")
const GOLD := Color("f3f38c")
const GREEN := Color("34ff9a")
const CYAN := Color("4dffd9")
const RED := Color("c04040")
var out_dir := "res://docs/design/mockups/"


func _initialize() -> void:
	root.size = Vector2i(960, 540)
	var shots := {"unit_card": _unit_card, "officer_card": _officer_card, "briefing": _briefing, "upgrade_picker": _upgrades}
	for k in shots:
		var c := Control.new()
		c.size = Vector2(960, 540)
		root.add_child(c)
		var bg := ColorRect.new()
		bg.color = BG
		bg.size = c.size
		c.add_child(bg)
		shots[k].call(c)
		await process_frame
		await process_frame
		await process_frame
		root.get_texture().get_image().get_region(Rect2i(0, 0, 960, 540)).save_png(ProjectSettings.globalize_path(out_dir + k + ".png"))
		c.queue_free()
		await process_frame
	quit()


func _box(p: Control, pos: Vector2, sz: Vector2, col := PANEL, edge := EDGE) -> Panel:
	var b := Panel.new()
	b.position = pos
	b.size = sz
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	b.add_theme_stylebox_override("panel", s)
	p.add_child(b)
	return b


func _t(p: Control, text: String, pos: Vector2, size := 14, col := TXT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	p.add_child(l)
	return l


func _bar(p: Control, pos: Vector2, w: float, frac: float, col: Color) -> void:
	var r := ColorRect.new()
	r.color = Color("343434")
	r.position = pos
	r.size = Vector2(w, 10)
	p.add_child(r)
	var f := ColorRect.new()
	f.color = col
	f.position = pos
	f.size = Vector2(w * frac, 10)
	p.add_child(f)


func _title(p: Control, s: String) -> void:
	_t(p, s, Vector2(16, 10), 18, GOLD)


func _unit_card(c: Control) -> void:
	_title(c, "MOCK-UP 1: UNIT CARD (a card in the panel_layout system: drag, fold, dock)")
	_box(c, Vector2(20, 50), Vector2(300, 440))
	_t(c, "UNIT  -  Battle Tank  x3", Vector2(32, 58), 16, GOLD)
	_t(c, "Rank: Sergeant   ^^^   6 battles, 9 kills", Vector2(32, 86))
	_t(c, "Squad Alpha  -  Sgt. Wren Varga (Cunning)", Vector2(32, 108))
	_t(c, "HP", Vector2(32, 138), 12, DIM); _bar(c, Vector2(70, 142), 220, 0.72, GREEN)
	_t(c, "Morale  Steady", Vector2(32, 160), 12, DIM); _bar(c, Vector2(130, 164), 160, 0.58, CYAN)
	_t(c, "Strong vs: vehicles, buildings", Vector2(32, 192), 13, GREEN)
	_t(c, "Weak vs: rockets, hunters, infantry up close", Vector2(32, 212), 13, RED)
	_t(c, "Upgrade: Reactive armour (tier 1)", Vector2(32, 240))
	_t(c, "ORDERS (post list)", Vector2(32, 272), 13, GOLD)
	_t(c, "1  Hold east ridge        <- now", Vector2(40, 294), 13, GOLD)
	_t(c, "2  Guard harvester H2", Vector2(40, 314), 13)
	_t(c, "3  Retreat to HQ  (if below 40%)", Vector2(40, 334), 13, DIM)
	_t(c, "Reinforcement: Alpha is full (3/3). Base keeps 3.", Vector2(32, 372), 12, DIM)
	_t(c, "Display only: no buttons change the sim here.", Vector2(32, 440), 12, DIM)
	_t(c, "[ Officer card ]   [ Select squad ]", Vector2(32, 460), 13, CYAN)
	_t(c, "Steady colours only. No blinking, no pulsing.", Vector2(340, 70), 14, DIM)
	_t(c, "Fields come from existing state:\nrank.gd, squad.gd, orders_list.gd,\nreinforce.gd, morale.gd, G.UNITS hint.\nNothing new is stored for this card.", Vector2(340, 110), 14, TXT)


func _officer_card(c: Control) -> void:
	_title(c, "MOCK-UP 2: OFFICER IDENTITY CARD")
	_box(c, Vector2(20, 50), Vector2(430, 470))
	_t(c, "Sgt. Wren Varga   \"Alpha-1\"", Vector2(32, 58), 18, GOLD)
	_t(c, "Rank: Sergeant ^^^        Trait: CUNNING", Vector2(32, 88))
	_t(c, "\"Never fights fair if there is a rock to hide behind.\"", Vector2(32, 112), 13, DIM)
	_t(c, "Confidence", Vector2(32, 146), 12, DIM); _bar(c, Vector2(120, 150), 200, 0.7, GREEN)
	_t(c, "Trust in you", Vector2(32, 168), 12, DIM); _bar(c, Vector2(120, 172), 200, 0.55, CYAN)
	_t(c, "PERKS", Vector2(32, 204), 14, GOLD)
	_t(c, "Sergeant  +  Cover specialist: squad takes -15% damage in cover", Vector2(40, 228), 13, GREEN)
	_t(c, "Captain    -  Flank scout: finds a flank path (unlocks at 10 pts)", Vector2(40, 250), 13, DIM)
	_t(c, "Commander -  Ambush: first volley from cover +25% (locked)", Vector2(40, 272), 13, DIM)
	_t(c, "SERVICE RECORD", Vector2(32, 310), 14, GOLD)
	_t(c, "Missions 4    Battles 17    Kills 31    Losses 5", Vector2(40, 334), 13)
	_t(c, "Medal: Held the East Ridge (M3)   Medal: No man lost (M4)", Vector2(40, 356), 13)
	_t(c, "[ Praise ]  [ Encourage ]  [ Reprimand ]", Vector2(32, 410), 14, CYAN)
	_t(c, "Same buttons and cooldown as today (officer.gd).", Vector2(32, 440), 12, DIM)
	_t(c, "Roll of honour is a separate list:\n  Sgt. Hale Ostrander - fell at the river, M6.\n  Pvt. Mira Kell - fell at the bridge, M7.", Vector2(480, 80), 14)
	_t(c, "A perk is a small rule change that\nmatches the trait. It is not a flat +%.\nUnlocked by RANK, not by the player's\nchoice; shown grey until earned.", Vector2(480, 200), 14, DIM)


func _briefing(c: Control) -> void:
	_title(c, "MOCK-UP 3: BRIEFING WITH OFFICER CHOICE (new step after the goal page)")
	_box(c, Vector2(20, 50), Vector2(920, 470))
	_t(c, "Mission 5: Hold the Hill", Vector2(36, 58), 20, GOLD)
	_t(c, "Choose who leads each squad. Officers who survive carry on to the next mission.", Vector2(36, 92), 14)
	var rows := [["Alpha (6 troopers)", "Sgt. Wren Varga", "Sergeant", "Cunning", "4 missions"],
		["Bravo (3 tanks)", "Pvt. Tobin Sable", "Private", "Bold", "2 missions"],
		["Charlie (5 rockets)", "[ empty: pick one ]", "", "", ""]]
	var y := 130
	for r in rows:
		_box(c, Vector2(36, y), Vector2(540, 56), Color("343434"))
		_t(c, r[0], Vector2(48, y + 6), 14, GOLD)
		_t(c, "%s   %s   %s   %s" % [r[1], r[2], r[3], r[4]], Vector2(48, y + 28), 13)
		y += 66
	_t(c, "AVAILABLE OFFICERS", Vector2(600, 126), 14, GOLD)
	_t(c, "Capt. Kell Dreth   Captain  Steady\nSgt. Mira Hale   Sergeant  Careful\nPvt. Ines Brandt   Private  Anxious\nNew recruit (random trait)", Vector2(600, 152), 13)
	_t(c, "ROLL OF HONOUR\nSgt. Hale Ostrander  M6\nPvt. Mira Kell  M7", Vector2(600, 270), 13, DIM)
	_t(c, "Click a squad row, then an officer, to assign.\nUnassigned squads get the best free officer.", Vector2(36, 340), 13, DIM)
	_t(c, "[ Auto-assign ]     [ Start mission ]   (Enter)", Vector2(36, 470), 15, CYAN)


func _upgrades(c: Control) -> void:
	_title(c, "MOCK-UP 4: UPGRADE PICKER (Workshop card). Exclusive choice per tier.")
	_box(c, Vector2(20, 50), Vector2(920, 470))
	_t(c, "WORKSHOP  -  Battle Tank (selected: 3)", Vector2(36, 58), 18, GOLD)
	var tiers := [["Tier 1 (150 crystals)", ["Smoke launcher\nOne cloud, 20 s reload: breaks\nenemy line of sight", "Reactive armour\nFirst rocket hit each fight\nis halved", "Sensor mast\n+40% sight, shows mines\nand hidden units"]],
		["Tier 2 (300 crystals, needs a tier 1 pick)", ["Siege mode\nStand still: range +30%,\ncannot move for 3 s", "Ram plating\nCrushes light units,\n-15% speed", "Repair arm\nSlowly repairs itself\nand a tank next to it"]]]
	var y := 100
	for t in tiers:
		_t(c, t[0], Vector2(36, y), 14, DIM)
		var x := 36
		for o in t[1]:
			var picked: bool = o.begins_with("Reactive") and y == 100
			_box(c, Vector2(x, y + 24), Vector2(290, 120), Color("2f3a2f") if picked else Color("343434"), GREEN if picked else EDGE)
			_t(c, o, Vector2(x + 10, y + 32), 13, GREEN if picked else TXT)
			x += 300
		y += 170
	_t(c, "Picked options are locked in (exclusive). A green frame = chosen. No flashing.", Vector2(36, 446), 13, DIM)
	_t(c, "[ Buy for selected unit ]   [ Buy for whole squad (x3 cost) ]", Vector2(36, 476), 15, CYAN)
