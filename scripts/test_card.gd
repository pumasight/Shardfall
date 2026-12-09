# Shardfall - GPL-3.0-or-later
## Job change #203: the TEST card. Lists the open objectives from test_objectives.gd; each row has Pass and Broken
## (Broken asks for a one-line note). A passed row disappears. Display only: it never touches the simulation.
## Key Ctrl+T, the Esc menu and the title screen open it. Steady colours, nothing flashes.
extends CanvasLayer

const Obj = preload("res://scripts/test_objectives.gd")
const COL_OPEN := Color(0.85, 0.9, 0.95)
const COL_BROKEN := Color(0.78, 0.45, 0.32)   # red-brown
var main                    # main.gd, used only for the Start buttons
var panel: PanelContainer
var _box: VBoxContainer
var _head: Label
var _note_for := ""         # id whose Broken note box is open
var _start_armed := ""      # id whose Start asked "sure?" because a game is running


func _ready() -> void:
	layer = 130   # above the HUD and the title screen (128), so one card serves both
	visible = false
	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -300.0
	panel.offset_right = 300.0
	panel.offset_top = -260.0
	panel.offset_bottom = 260.0
	add_child(panel)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.14, 0.97)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	var outer := VBoxContainer.new()
	panel.add_child(outer)
	var top := HBoxContainer.new()
	outer.add_child(top)
	_head = Label.new()
	_head.add_theme_font_size_override("font_size", 18)
	_head.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(hide_card)
	top.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(580, 440)
	outer.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_box)


func is_open() -> bool:
	return visible


func toggle() -> void:
	if visible:
		hide_card()
	else:
		rebuild()
		visible = true


func hide_card() -> void:
	visible = false
	_note_for = ""
	_start_armed = ""


## Rebuilds the rows from the data and the saved answers (after every answer).
func rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)
	var list: Array = Obj.listed()
	var open_n: int = Obj.open_count()
	_head.text = "TEST - %d to test" % open_n if not list.is_empty() else "TEST - nothing left to test"
	for e in list:
		_box.add_child(_row(e))
	if list.is_empty():
		var l := Label.new()
		l.text = "All objectives are passed. Thank you."
		_box.add_child(l)


func _row(e: Dictionary) -> Control:
	var broken: bool = e["status"] == "broken"
	var v := VBoxContainer.new()
	v.name = "row_" + String(e["id"])
	v.add_child(_text("%s%s   (%s)" % ["BROKEN: " if broken else "", e["title"], e["from"]], 15, COL_BROKEN if broken else COL_OPEN))
	v.add_child(_text("Try: " + String(e["how"]), 12, Color(0.75, 0.85, 0.95)))
	v.add_child(_text("Expect: " + String(e["expect"]), 12, Color(0.6, 0.7, 0.8)))
	if broken and String(e.get("note", "")) != "":
		v.add_child(_text("Your note: " + String(e["note"]), 12, COL_BROKEN))
	var row := HBoxContainer.new()
	v.add_child(row)
	if e.has("start"):
		var s := Button.new()
		s.name = "start"
		s.text = "Start it" if _start_armed != e["id"] else "Game running: press again to start"
		s.pressed.connect(_start.bind(e))
		row.add_child(s)
	var p := Button.new()
	p.name = "pass"
	p.text = "Pass"
	p.pressed.connect(answer.bind(e["id"], "done", ""))
	row.add_child(p)
	var b := Button.new()
	b.name = "broken"
	b.text = "Broken"
	b.pressed.connect(_open_note.bind(e["id"]))
	row.add_child(b)
	if _note_for == e["id"]:
		var nr := HBoxContainer.new()
		var le := LineEdit.new()
		le.name = "note"
		le.placeholder_text = "What went wrong? (one line, optional)"
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_submitted.connect(func(t: String): answer(e["id"], "broken", t))
		nr.add_child(le)
		var ok := Button.new()
		ok.name = "send"
		ok.text = "Save"
		ok.pressed.connect(func(): answer(e["id"], "broken", le.text))
		nr.add_child(ok)
		v.add_child(nr)
		(func(): if is_instance_valid(le) and le.is_inside_tree():
			le.grab_focus()).call_deferred()
	return v


func _text(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _open_note(id: String) -> void:
	_note_for = id
	rebuild()


## A Pass or Broken answer: saved, logged, and the list redrawn (a passed row is gone).
func answer(id: String, result: String, note: String) -> void:
	Obj.mark(id, result, note)
	_note_for = ""
	rebuild()


## "start" is a mission or drill id for start_new_game. A running game asks for a second press first.
func _start(e: Dictionary) -> void:
	if main == null:
		return
	if main._needs_quit_confirm() and _start_armed != e["id"]:
		_start_armed = e["id"]
		rebuild()
		return
	hide_card()
	main.start_new_game(int(e["start"]))
