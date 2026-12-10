# Shardfall - GPL-3.0-or-later
## Job change #203: the TEST card. Lists the open objectives from test_objectives.gd; each row has Pass and Broken
## (Broken asks for a one-line note). A passed row disappears. Display only: it never touches the simulation.
## Key Ctrl+T, the Esc menu and the title screen open it. Steady colours, nothing flashes.
## #206: opens on the objectives NEW since the last finished round (Show everything = all), Start sets the game up
## (mission + seed) and leaves a small strip in the bottom-left corner with how/expect and one-key answers:
## F6 Pass, F7 Broken (one-line note), F8 report something else. Also Can't tell and Skip (neither closes the item).
## Broken and free notes attach the game time, mission, build, a screenshot, a report folder and a save snapshot.
extends CanvasLayer

const Obj = preload("res://scripts/test_objectives.gd")
const COL_OPEN := Color(0.85, 0.9, 0.95)
const COL_BROKEN := Color(0.78, 0.45, 0.32)   # red-brown
const Report = preload("res://scripts/report.gd")
const SG = preload("res://scripts/savegame.gd")
## Tests point this at a scratch folder; "" = user://testsaves/
static var saves_dir := "user://testsaves/"
var show_all := false
var strip: PanelContainer
var _strip_box: VBoxContainer
var _strip_note := ""       # "" | "broken" | "free": which note box the strip shows
var _img: Image = null      # picture grabbed when a note box opened (null headless)
var build_n := -1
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
	panel.visible = false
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
	strip = PanelContainer.new()
	strip.name = "strip"
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_left = 8.0
	strip.offset_right = 408.0
	strip.offset_top = -8.0
	strip.offset_bottom = -8.0
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.08, 0.1, 0.14, 0.9)
	ssb.set_content_margin_all(8)
	strip.add_theme_stylebox_override("panel", ssb)
	_strip_box = VBoxContainer.new()
	strip.add_child(_strip_box)
	strip.visible = false
	add_child(strip)
	refresh_strip()


func is_open() -> bool:
	return visible and panel.visible


## The card (panel) and the strip are two parts of this layer: the layer stays visible while a strip is showing.
func toggle() -> void:
	if panel.visible and visible:
		hide_card()
	else:
		rebuild()
		panel.visible = true
		visible = true


func hide_card() -> void:
	panel.visible = false
	_note_for = ""
	_start_armed = ""
	visible = strip.visible


## The top-right of the card: how many are new and how long it takes.
func _head_text(list: Array) -> String:
	if list.is_empty():
		return "TEST - nothing left to test"
	var n := 0
	for e in list:
		if e["status"] != "broken":
			n += 1
	return "TEST - %d %s, about %d min" % [n, "to test" if show_all else "new since you last tested", Obj.minutes(list.filter(func(e): return e["status"] != "broken"))]


## Rebuilds the rows from the data and the saved answers (after every answer).
func rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
		_box.remove_child(c)
	var list: Array = Obj.new_list(show_all)
	_head.text = _head_text(list)
	var tg := CheckButton.new()
	tg.name = "show_all"
	tg.text = "Show everything"
	tg.button_pressed = show_all
	tg.toggled.connect(func(on: bool):
		show_all = on
		rebuild())
	_box.add_child(tg)
	for e in list:
		_box.add_child(_row(e))
	if list.is_empty():
		var l := Label.new()
		l.text = "Nothing new to test. Thank you." if not show_all else "All objectives are passed. Thank you."
		_box.add_child(l)
	refresh_strip()


func _row(e: Dictionary) -> Control:
	var broken: bool = e["status"] == "broken"
	var v := VBoxContainer.new()
	v.name = "row_" + String(e["id"])
	var tag: String = {"broken": "BROKEN: ", "cant": "(can't tell yet) ", "skip": "(skipped) "}.get(e["status"], "")
	v.add_child(_text("%s%s   (%s, ~%d min)" % [tag, e["title"], e["from"], int(e["mins"])], 15, COL_BROKEN if broken else COL_OPEN))
	v.add_child(_text("Try: " + String(e["how"]), 12, Color(0.75, 0.85, 0.95)))
	v.add_child(_text("Expect: " + String(e["expect"]), 12, Color(0.6, 0.7, 0.8)))
	if broken and String(e.get("note", "")) != "":
		v.add_child(_text("Your note: " + String(e["note"]), 12, COL_BROKEN))
	var row := HBoxContainer.new()
	v.add_child(row)
	var s := Button.new()
	s.name = "start"
	if e.has("start"):
		s.text = "Start it" if _start_armed != e["id"] else "Game running: press again to start"
	else:
		s.text = "Try it in this game"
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
	for pair in [["cant", "Can't tell"], ["skip", "Skip for now"]]:
		var x := Button.new()
		x.name = pair[0]
		x.text = pair[1]
		x.pressed.connect(answer.bind(e["id"], pair[0], ""))
		row.add_child(x)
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


func _text(t: String, size: int, col: Color, width := 560) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _open_note(id: String) -> void:
	await _grab()
	_note_for = id
	rebuild()


## Picture of the game as it is now (display only; none in headless). The card itself is in the picture on purpose:
## hiding it for a frame would flicker.
func _grab() -> void:
	_img = null
	if main == null or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_img = main.get_viewport().get_texture().get_image()


## What the job needs to reproduce a Broken or a free note: report folder (screenshot, replay, messages, summary),
## a save snapshot, and one line of context. Returns the text stored in the results file.
func attachments(id: String) -> String:
	var ctx := "t=%ds mission=%s build=%s" % [int(G.time), str(main.level.get("id", "?")) if main != null else "?", Obj.build_label()]
	var parts: Array = [ctx]
	if main != null and G.hud != null:
		var folder: String = Report.write(main, "test objective %s" % id, _img)
		if folder != "":
			parts.append("report " + folder)
		if not G.units_of(0).is_empty():
			DirAccess.make_dir_recursive_absolute(saves_dir)
			var path := "%s%s-%s.save" % [saves_dir, id, Report.stamp()]
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify(SG.capture(main), "\t", true, true))
				parts.append("save " + ProjectSettings.globalize_path(path))
	_img = null
	return "; ".join(parts)


## A Pass / Broken / Can't tell / Skip answer: saved, logged, and the list redrawn.
func answer(id: String, result: String, note: String) -> void:
	var attach := attachments(id) if result == "broken" else ""
	Obj.mark(id, result, note, attach)
	_note_for = ""
	_strip_note = ""
	if Obj.active_id() == id:
		Obj.set_active("")
	if result == "done" or result == "broken":
		Obj.finish_round_if_done(_build())
	rebuild()


## F8 / "Report something else": a note about something not on the list.
func free_note(note: String) -> String:
	var id: String = Obj.add_free_note(note, attachments("free"))
	_strip_note = ""
	refresh_strip()
	return id


func _build() -> int:
	if build_n < 0:
		build_n = Obj.current_build()
	return build_n


## "start" is a mission id for start_new_game; without it the objective is tried in the game that is running.
## The objective becomes the active one (the strip shows it, also after the scene reload a new mission causes).
func _start(e: Dictionary) -> void:
	if main == null:
		return
	if e.has("start") and main._needs_quit_confirm() and _start_armed != e["id"]:
		_start_armed = e["id"]
		rebuild()
		return
	Obj.set_active(e["id"])
	hide_card()
	if e.has("start"):
		if e.has("seed"):
			preload("res://scripts/replay.gd").restart_seed = str(e["seed"])   # same seed every time, so the thing happens the same way
		main.start_new_game(int(e["start"]))
	refresh_strip()


## ---- the corner strip
func strip_visible() -> bool:
	return strip.visible


func refresh_strip() -> void:
	for c in _strip_box.get_children():
		_strip_box.remove_child(c)
		c.queue_free()
	var e: Dictionary = Obj.get_entry(Obj.active_id())
	if e.is_empty() or e["status"] == "done":
		strip.visible = false
		visible = panel.visible
		return
	strip.visible = true
	visible = true
	_strip_box.add_child(_text("TEST: " + String(e["title"]), 14, Color(1.0, 0.95, 0.7), 380))
	_strip_box.add_child(_text("Try: " + String(e["how"]), 12, Color(0.75, 0.85, 0.95), 380))
	_strip_box.add_child(_text("Expect: " + String(e["expect"]), 12, Color(0.6, 0.7, 0.8), 380))
	var row := HBoxContainer.new()
	_strip_box.add_child(row)
	for spec in [["pass", "Pass (F6)"], ["broken", "Broken (F7)"], ["cant", "Can't tell"], ["skip", "Skip"]]:
		var b := Button.new()
		b.name = "s_" + spec[0]
		b.text = spec[1]
		b.pressed.connect(_strip_answer.bind(spec[0]))
		row.add_child(b)
	var row2 := HBoxContainer.new()
	_strip_box.add_child(row2)
	var fb := Button.new()
	fb.name = "s_free"
	fb.text = "Report something else (F8)"
	fb.pressed.connect(_strip_free)
	row2.add_child(fb)
	var lb := Button.new()
	lb.name = "s_list"
	lb.text = "List"
	lb.pressed.connect(toggle)
	row2.add_child(lb)
	if _strip_note != "":
		var le := LineEdit.new()
		le.name = "s_note"
		le.placeholder_text = "What went wrong? Enter saves, Esc cancels" if _strip_note == "broken" else "What did you see? Enter saves, Esc cancels"
		le.text_submitted.connect(_strip_submit)
		le.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
				_strip_note = ""
				refresh_strip()
				le.accept_event())
		_strip_box.add_child(le)
		(func(): if is_instance_valid(le) and le.is_inside_tree():
			le.grab_focus()).call_deferred()


func _strip_answer(result: String) -> void:
	var id: String = Obj.active_id()
	if id == "":
		return
	if result == "broken":
		await _grab()
		_strip_note = "broken"
		refresh_strip()
		return
	answer(id, "done" if result == "pass" else result, "")
	if G.hud != null:
		G.hud.message("Test answer saved.", Color(0.6, 1.0, 0.7))


func _strip_free() -> void:
	await _grab()
	_strip_note = "free"
	refresh_strip()


func _strip_submit(t: String) -> void:
	if _strip_note == "broken":
		answer(Obj.active_id(), "broken", t)
	elif _strip_note == "free":
		free_note(t)
	if G.hud != null:
		G.hud.message("Test note saved.", Color(0.6, 1.0, 0.7))


## F6 / F7 / F8 while a strip shows. Returns true when the key was used (the game must not also act on it).
func handle_key(k: int) -> bool:
	if not strip.visible or _strip_note != "":
		return false
	if k == KEY_F6:
		_strip_answer("pass")
	elif k == KEY_F7:
		_strip_answer("broken")
	elif k == KEY_F8:
		_strip_free()
	else:
		return false
	return true
