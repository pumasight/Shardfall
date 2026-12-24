# Shardfall - GPL-3.0-or-later
## Job change #97: the Esc pause menu (Resume, Save, Load, Options, Controls, Quit to menu).
## It only builds the buttons and reports which one was pressed. main.gd decides what each action does,
## so the menu never touches the simulation itself.
extends Node

signal action(what: String)

const HINTS := {
	"resume": "Back to the game.",
	"save": "Save to the quick slot (F5).",
	"load": "Load the quick slot (F8).",
	"options": "Display, sound and gameplay options (F4).",
	"controls": "List of keys and mouse controls (F1).",
	"screenshot": "Save a picture of the game window.",
	"playtest": "New things to try: the play-test checklist. The number is how many are untested.",
	"tests": "Things to play and check: Pass or Broken for each (Ctrl+T). Answers go to reports/test-results.md.",
	"report": "Save a folder with the replay, messages, logs and a picture, so a problem can be looked at. Key: End. Nothing is sent anywhere.",
	"movie": "Start or stop recording a movie of the game.",
	"export_replay": "Turn the last saved game (replay) into a movie file, made in the background.",
	"restart": "Start this mission again from the beginning.",
	"replay": "Watch the last game again.",
	"quit": "Leave this game and go to the title screen.",
	"quit_game": "Close Shardfall.",
}
const ITEMS := [
	["resume", "Resume"],
	["new_game", "New game"],
	["skip", "Skip to action"],
	["history", "Message history (show / hide)"],
	["save", "Save (quick slot)"],
	["load", "Load (quick slot)"],
	["options", "Options"],
	["controls", "Controls"],
	["screenshot", "Screenshot"],   # Job change #152
	["playtest", "To test  (F10)"],   # Tim 2026-12-24: was the TO TEST side card
	["tests", "Test objectives (Ctrl+T)"],   # Job change #203
	["report", "Report a problem"],   # Job change #176
	["movie", "Record movie (start / stop)"],
	["export_replay", "Export last replay as movie"],
	["restart", "Restart this skirmish"],   # Job change #135
	["replay", "Replay last game"],   # Job change #95c: plays the newest file in user://replays/
	["quit", "Quit to menu"],
	["quit_game", "Quit game"],   # fix: quit game; main.gd asks first if progress is unsaved
]

## Side panel buttons (request 1): the same actions as the menu, shared through main._menu_action.
## Row: action key, button label, tooltip (with the hotkey). main.gd checks every key is handled (sidepanel test).
const SIDE_ITEMS := [
	["new_game", "New game", "Starts the last played mission (L1 the first time). M opens the mission list. Asks first if progress is unsaved."],
	["restart", "Restart", "Same map, same seed, from the start. Asks first if progress is unsaved."],
	["skip", "Skip to action", "[ : run at 4x until an enemy, alert or hit, then back to your speed."],
	["save", "Save", "F5: quick save (slot 'quick')."],
	["load", "Load", "F8: quick load (slot 'quick')."],
	["options", "Options", "Switches and UI size are on the level panel (M)."],
	["controls", "Controls", "F1: the controls list."],
	["quit_game", "Quit game", "Ctrl+Q: leave Shardfall. Asks first if progress is unsaved."],
]

var panel: PanelContainer
# Whether the sim was already paused before the menu opened, so Resume puts that state back.
var was_paused := false
var _to_test: Button


func build(parent: Node) -> void:   # the HUD is a CanvasLayer, not a Control
	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -150.0
	panel.offset_right = 150.0
	panel.offset_top = -340.0   # taller since the Replay item (#95c)
	panel.offset_bottom = 340.0
	panel.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	box.add_child(title)
	for item in ITEMS:
		var b := Button.new()
		b.text = item[1]
		b.custom_minimum_size = Vector2(260, 36)
		# The lambda captures the loop value by copy, so each button keeps its own name.
		b.tooltip_text = HINTS.get(item[0], "")
		b.pressed.connect(func(): action.emit(item[0]))
		box.add_child(b)
		if item[0] == "playtest":
			_to_test = b
	# Job change #140: brightness - / + with live preview (same saved value as F4 > Display)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	var bl := Label.new()
	bl.text = G.Display.label()
	bl.custom_minimum_size = Vector2(150, 0)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for pair in [["-", -1], ["+", 1]]:
		var bb := Button.new()
		bb.text = pair[0]
		bb.custom_minimum_size = Vector2(44, 32)
		bb.tooltip_text = "Makes the 3D view darker or brighter. Cards and text stay the same."
		bb.pressed.connect(func():
			G.Display.step_brightness(pair[1])
			G.Display.apply_live()
			bl.text = G.Display.label())
		if pair[1] < 0:
			brow.add_child(bb)
			brow.add_child(bl)
		else:
			brow.add_child(bb)
	box.add_child(brow)
	parent.add_child(panel)


func is_open() -> bool:
	return panel != null and panel.visible


func open(paused_now: bool) -> void:
	was_paused = paused_now
	_to_test.text = "To test: %d  (F10)" % G.hud.pt_count
	panel.visible = true


func close() -> void:
	panel.visible = false
