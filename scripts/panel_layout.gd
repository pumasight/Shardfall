# Shardfall - GPL-3.0-or-later
# Job change #120 step 1: HUD cards can be dragged anywhere by their header (right-click header = reset).
extends Node
## Cards start inside containers. On the first drag a card moves to a free layer (a full-screen Control that
## ignores the mouse), so it never blocks map clicks outside its own rectangle.

const KEEP_HEADER := 40.0   # at least this many pixels of the header stay on screen
const HEADER_H := 28.0
const DRAG_START := 5.0     # pixels of mouse movement before a press counts as a drag

var free_layer: Control
var cards := {}      # title -> {card, home, index, head}
var window_size := Callable()   # returns Vector2; the test overrides it
var just_dragged := false
## Step 2: positions are saved as fractions of the window, so they survive a resolution change.
var path := "user://layout.json"
const FLOATING := ["COMMANDERS", "OFFICER", "ORDERS"]
const RETIRED := ["GAME", "STRUCTURES", "UNITS"]   # Tim 2026-12-24: no longer cards on screen, whatever a layout says
var retired: Array = RETIRED.duplicate()
var persist := OS.get_environment("SHARDFALL_TEST") == ""   # tests opt in, so they never read Tim's file
var saved := {}      # title -> [fx, fy]
var _press := {}     # title -> mouse position at press
var _drag := {}      # title -> offset of the mouse inside the card


## Keeps the whole panel on screen when it fits (a panel wider/taller than the window keeps its top-left in view),
## (Before the "runaway panel" fix only 40 px had to stay visible.)
static func clamp_pos(pos: Vector2, size: Vector2, win: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, 0.0, maxf(0.0, win.x - size.x)),
		clampf(pos.y, 0.0, maxf(0.0, win.y - size.y)))


## True while any panel drag/resize is in progress (main.gd then ignores Space/M so a drag can never pause).
func busy() -> bool:
	return not (_press.is_empty() and _drag.is_empty() and _sdrag.is_empty() and _rdrag.is_empty() and _zdrag.is_empty())


func setup(layer: Control) -> void:
	free_layer = layer


func win() -> Vector2:
	if window_size.is_valid():
		return window_size.call()
	if not is_inside_tree():   # a HUD built outside the scene tree (some tests): use the project's default window
		return Vector2(1600, 900)
	return get_viewport().get_visible_rect().size


func register(title: String, card: Control, head: Control) -> void:
	cards[title] = {"card": card, "home": null, "index": 0, "head": head}
	head.gui_input.connect(_on_head_input.bind(title))
	if saved.is_empty():   # tests and screenshot runs start in the shipped Default too (they never read Tim's file)
		load_saved()
	if saved.has("dock:" + title):
		call_deferred("_restore_dock", title)
	elif saved.has(title):
		call_deferred("_apply_saved", title)
	if saved.has("opacity:" + title) or saved.has("hidden:" + title):
		call_deferred("_apply_look", title)


func is_free(title: String) -> bool:
	return cards.has(title) and cards[title]["card"].get_parent() == free_layer


## Moves a card to a screen position (pixels), taking it out of its container if needed.
func move_card(title: String, pos: Vector2) -> void:
	if title in FLOATING:   # saved layouts must not pull these out of the panel beside the commander
		return
	if not cards.has(title):
		return
	var c: Dictionary = cards[title]
	var card: Control = c["card"]
	if card.get_parent() != free_layer:
		var cur: Node = card.get_parent()
		if c["home"] == null:   # a docked card keeps its ORIGINAL home so Reset still works
			c["home"] = cur
			c["index"] = card.get_index()
		var gp := card.global_position
		cur.remove_child(card)
		free_layer.add_child(card)
		card.size = card.get_combined_minimum_size()
		if pos == Vector2.INF:
			pos = gp
	card.position = clamp_pos(pos, card.size, win())
	_remember(title)


## Right-click: put the card back in its original container.
func reset_card(title: String) -> void:
	if not cards.has(title) or cards[title]["home"] == null:
		return
	var c: Dictionary = cards[title]
	var card: Control = c["card"]
	var home: Node = c["home"]
	card.get_parent().remove_child(card)
	home.add_child(card)
	home.move_child(card, mini(int(c["index"]), home.get_child_count() - 1))
	c["home"] = null
	saved.erase(title)
	saved.erase("dock:" + title)
	reset_body_size(title)
	save_saved()


## Docking: dropping a card over the right column inserts it there (a stack that scrolls with the column).
const DOCK_W := 250.0
const DOCK_MAX_W := 380.0
var dock_target: Control        # the column's VBoxContainer (set by hud.gd)
var dock_rect := Callable()     # returns the column's global Rect2; tests override


func is_docked(title: String) -> bool:
	return cards.has(title) and dock_target != null and cards[title]["card"].get_parent() == dock_target


## Which slot of the column a drop at screen y would land in (0 = top).
func dock_index_at(y: float) -> int:
	var i := 0
	for ch in dock_target.get_children():
		if ch is Control and ch.visible and y > ch.global_position.y + ch.size.y * 0.5:
			i += 1
	return i


func dock_card(title: String, index := -1) -> void:
	if title in FLOATING:   # saved layouts must not pull these out of the panel beside the commander
		return
	if not cards.has(title) or dock_target == null:
		return
	var c: Dictionary = cards[title]
	var card: Control = c["card"]
	if card.get_parent() == dock_target:
		return
	if c["home"] == null:
		c["home"] = card.get_parent()
		c["index"] = card.get_index()
	card.get_parent().remove_child(card)
	dock_target.add_child(card)
	card.size_flags_horizontal = Control.SIZE_FILL
	if _bz.has(title):   # narrow to the column so a wide card (752 px of buttons) cannot blow the column up
		set_body_size(title, Vector2(DOCK_W, 0.0))
	if index >= 0:
		dock_target.move_child(card, mini(index, dock_target.get_child_count() - 1))
	saved.erase(title)
	saved["dock:" + title] = [dock_target.get_children().find(card)]
	_refit_dock()
	save_saved()


## Float a docked card: it keeps its place on screen.
## The column is as wide as its widest docked card (grows leftwards) and shrinks back when that card leaves.
func _refit_dock() -> void:
	var side := _side_panel()
	if side:
		side.offset_right = 0.0
		side.offset_left = -maxf(250.0, minf(side.get_combined_minimum_size().x, 480.0))   # grows leftwards, never off the right edge
		# #142: do NOT set side.size here. Forcing size 0 made the PanelContainer sort its child (the scroll
		# column) at a negative x, so every docked card jumped off the panel. The offsets already give the width.
		side.queue_sort()


## The right-edge PanelContainer that holds the scrolling column. dock_target's parent is the ScrollContainer, and
## #142 found that the offsets were being written to THAT (moving the scroll area to a negative x).
func _side_panel() -> Control:
	if dock_target == null:
		return null
	var p := dock_target.get_parent()
	if p is ScrollContainer:
		p = p.get_parent()
	return p as Control


func _restore_dock(title: String) -> void:
	# MESSAGES stays off the column: news shows on the map, the history comes from the Esc menu.
	if dock_target != null and saved.has("dock:" + title) and title != "MESSAGES":
		dock_card(title, int(saved["dock:" + title][0]))


func float_card(title: String) -> void:
	if is_docked(title):
		move_card(title, Vector2.INF)
		saved.erase("dock:" + title)
		_refit_dock()
		save_saved()


## Thin line in the column showing where a dragged card will land. Hidden when the pointer is not over the column.
var _indicator: ColorRect


func update_drop_indicator(m: Vector2, dragging: bool) -> void:
	var show_it := dragging and dock_target != null and free_layer != null and _drop_over_dock(m)
	if not show_it:
		if _indicator:
			_indicator.visible = false
		return
	if _indicator == null:
		_indicator = ColorRect.new()
		_indicator.color = Color(0.4, 0.9, 1.0, 0.95)
		_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_indicator.z_index = 100
		free_layer.add_child(_indicator)
	var idx := dock_index_at(m.y)
	var kids: Array = dock_target.get_children().filter(func(n): return n is Control and n.visible)
	var rect: Rect2 = dock_rect.call()
	var y := rect.position.y
	if idx > 0 and idx <= kids.size():
		y = kids[idx - 1].global_position.y + kids[idx - 1].size.y
	elif idx == 0 and not kids.is_empty():
		y = kids[0].global_position.y
	_indicator.global_position = Vector2(rect.position.x, y - 1.5)
	_indicator.size = Vector2(rect.size.x, 3.0)
	_indicator.visible = true


func drop_indicator_visible() -> bool:
	return _indicator != null and _indicator.visible


func _drop_over_dock(m: Vector2) -> bool:
	return dock_rect.is_valid() and dock_target != null and (dock_rect.call() as Rect2).has_point(m)


func reset_all() -> void:
	for t in cards.keys():
		reset_card(t)


## Window fractions of every card that is free right now (kept in memory; written to disk by save_saved).
func _remember(title: String) -> void:
	var card: Control = cards[title]["card"]
	var w := win()
	saved[title] = [card.position.x / maxf(w.x, 1.0), card.position.y / maxf(w.y, 1.0)]


## Named layouts (#126). "Default" ships in data/layouts/default.json (same keys and window fractions as the player's
## file), "Classic" is the old right-hand column (the "new_layout" feature switch, next game), "My layout" is the
## player's own file in user://. Dragging anything while a shipped layout is active turns it into "My layout".
const LAYOUT_NAMES := ["Default", "Classic", "My layout"]
const SHIPPED := {"Default": "res://data/layouts/default.json"}
const CHOICE_PATH := "user://layout_choice.txt"
var active := ""
var export_path := ""   # tests override; empty = ~/Shardfall-layout.json
var _quiet := false


func _ensure_active() -> void:
	if active != "":
		return
	active = "My layout" if (persist and FileAccess.file_exists(path)) else "Default"
	if persist and FileAccess.file_exists(CHOICE_PATH):
		var n := FileAccess.get_file_as_string(CHOICE_PATH).strip_edges()
		if n in LAYOUT_NAMES:
			active = n


## Parses layout JSON text. Anything missing, corrupt or out of range gives a clean (clamped or empty) result.
static func parse(text: String) -> Dictionary:
	var out := {}
	var d = JSON.parse_string(text)
	if d is Dictionary:
		for k in d:
			var v = d[k]
			if v is Array and v.size() == 2 and (v[0] is float or v[0] is int) and (v[1] is float or v[1] is int):
				out[str(k)] = [clampf(float(v[0]), -1.0, 2.0), clampf(float(v[1]), -1.0, 2.0)]
			elif str(k).begins_with("dock:") and v is Array and v.size() == 1 and (v[0] is float or v[0] is int):
				out[str(k)] = [clampi(int(v[0]), 0, 20)]   # dock slot index (one number)
	return out


func _base_of(name: String) -> Dictionary:
	if SHIPPED.has(name) and FileAccess.file_exists(SHIPPED[name]):
		return parse(FileAccess.get_file_as_string(SHIPPED[name]))
	return {}


func save_saved() -> void:
	if not persist or _quiet:
		return
	_ensure_active()
	if active != "My layout":
		active = "My layout"
		_write_choice()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(saved))


func active_name() -> String:
	_ensure_active()
	return active


func _write_choice() -> void:
	if persist:
		var f := FileAccess.open(CHOICE_PATH, FileAccess.WRITE)
		if f:
			f.store_string(active)


func load_saved() -> void:
	saved = {}
	_ensure_active()
	if active == "My layout":
		if persist and FileAccess.file_exists(path):
			saved = parse(FileAccess.get_file_as_string(path))
	else:
		saved = _base_of(active)


## F4 > Layout: switch to a named layout now. Classic also sets the "new_layout" switch off (applies next game).
func choose_layout(name: String) -> void:
	if not name in LAYOUT_NAMES:
		return
	_ensure_active()
	active = name
	_write_choice()
	if persist:
		G.Features.set_state("new_layout", "off" if name == "Classic" else "auto")
	_quiet = true
	reset_all_saved()
	_quiet = false
	if name == "My layout":
		load_saved()
	_apply_all()


## Writes the current positions into "My layout" and makes it the active layout.
func save_as_mine() -> void:
	active = "My layout"
	_write_choice()
	save_saved()


## Puts every card where the saved dictionary says (after a layout switch).
func _apply_all() -> void:
	var w := win()
	var q := _quiet
	_quiet = true   # docking must not turn a shipped layout into "My layout"
	for t in cards.keys():
		if saved.has("dock:" + t):
			_restore_dock(t)
	_quiet = q
	for t in cards.keys():
		_apply_saved(t)
		_apply_look(t)
		if _bz.has(t) and saved.has("size:" + t):
			set_body_size(t, Vector2(saved["size:" + t][0] * w.x, saved["size:" + t][1] * w.y))


## Copies the current layout to ~/Shardfall-layout.json (to hand to the maintainer). Returns the path.
func export_layout() -> String:
	var dest := export_path
	if dest == "":
		dest = OS.get_environment("HOME").path_join("Shardfall-layout.json")
	var f := FileAccess.open(dest, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(saved, "\t"))
	return dest


func _apply_saved(title: String) -> void:
	if not cards.has(title) or not saved.has(title) or is_free(title):
		return
	var w := win()
	var keep: Array = saved[title]
	move_card(title, Vector2(keep[0] * w.x, keep[1] * w.y))


## "Reset all panels" / "Reset to the chosen layout": cards go home, then the chosen layout's values are re-applied.
func reset_all_saved() -> void:
	var q := _quiet
	_quiet = true
	reset_all()
	for t in cards.keys():
		reset_look(t)
	for t in shifts.keys():
		shifts[t] = Vector2.ZERO
	widths = {}
	for t in _bz.keys():
		reset_body_size(t)
	_ensure_active()
	saved = _base_of(active)
	_quiet = q
	if active == "My layout" and not q:
		save_saved()
	elif not q:
		_apply_all()


## Step 3a: panels whose place is computed by code every frame (top bar, objective box) keep a pixel SHIFT that
## the code adds to its own position. Dragging the panel itself (empty parts, not buttons) changes the shift.
var shifts := {}      # title -> Vector2 (pixels)
var _sdrag := {}      # title -> {press, start_shift}


func shift_of(title: String) -> Vector2:
	if not shifts.has(title):
		var k := "shift:" + title
		if saved.is_empty() and persist:
			load_saved()
		var w := win()
		if saved.has(k):
			shifts[title] = Vector2(saved[k][0] * w.x, saved[k][1] * w.y)
		else:
			shifts[title] = Vector2.ZERO
	return shifts[title]


## Keeps the panel (rect at its current shift) on screen: at least KEEP_HEADER px wide, whole header height.
func set_shift(title: String, panel: Control, want: Vector2) -> void:
	var cur := shift_of(title)
	var r := panel.get_global_rect()
	var base := r.position - cur
	var np := clamp_pos(base + want, r.size, win())
	shifts[title] = np - base
	var w := win()
	saved["shift:" + title] = [shifts[title].x / maxf(w.x, 1.0), shifts[title].y / maxf(w.y, 1.0)]


func reset_shift(title: String) -> void:
	shifts[title] = Vector2.ZERO
	saved.erase("shift:" + title)
	widths.erase(title)
	saved.erase("width:" + title)
	save_saved()


## Make a code-placed panel draggable by its own empty areas. Right-click = back to the default place.
func attach_shift_drag(title: String, panel: Control) -> void:
	panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton:
			if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
				reset_shift(title)
			elif ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.pressed:
					_sdrag[title] = {"press": panel.get_global_mouse_position(), "start": shift_of(title), "moving": false}
				else:
					if _sdrag.has(title) and _sdrag[title]["moving"]:
						just_dragged = true
						save_saved()
					_sdrag.erase(title)
		elif ev is InputEventMouseMotion and _sdrag.has(title):
			var d: Dictionary = _sdrag[title]
			var m := panel.get_global_mouse_position()
			if not d["moving"] and m.distance_to(d["press"]) < DRAG_START:
				return
			d["moving"] = true
			set_shift(title, panel, d["start"] + (m - d["press"])))


func _on_head_input(ev: InputEvent, title: String) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			if on_menu.is_valid():
				on_menu.call(title)
			else:
				reset_card(title)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				bring_to_front(title)
				_press[title] = cards[title]["head"].get_global_mouse_position()
			else:
				just_dragged = _drag.has(title)
				update_drop_indicator(Vector2.ZERO, false)
				if just_dragged:
					var mp: Vector2 = cards[title]["head"].get_global_mouse_position()
					if _drop_over_dock(mp):
						dock_card(title, dock_index_at(mp.y))
					else:
						saved.erase("dock:" + title)
					save_saved()
				_press.erase(title)
				_drag.erase(title)
	elif ev is InputEventMouseMotion and _press.has(title):
		var m: Vector2 = cards[title]["head"].get_global_mouse_position()
		if not _drag.has(title):
			if m.distance_to(_press[title]) < DRAG_START:
				return
			var card: Control = cards[title]["card"]
			_drag[title] = _press[title] - card.global_position
		move_card(title, m - _drag[title])
		update_drop_indicator(m, true)


## Header click handler: true when the click was really the end of a drag (so it must not fold the card).
func consume_drag() -> bool:
	var r := just_dragged
	just_dragged = false
	return r


## Step 3b: a code-placed panel can also be resized (width only for now). Saved as a fraction of the window width.
var widths := {}      # title -> pixels
var _rdrag := {}      # title -> {press, start}


func width_of(title: String, default_w: float) -> float:
	if not widths.has(title):
		var k := "width:" + title
		if saved.is_empty() and persist:
			load_saved()
		widths[title] = saved[k][0] * win().x if saved.has(k) else default_w
	return widths[title]


## Width is kept between min_w and the window width.
func set_width(title: String, want: float, min_w: float) -> void:
	var w := win()
	widths[title] = clampf(want, min_w, maxf(min_w, w.x))
	saved["width:" + title] = [widths[title] / maxf(w.x, 1.0), 0.0]


## A small handle control (placed by the HUD at the panel's bottom-right corner) that drags the panel width.
func attach_resize_handle(title: String, handle: Control, default_w: float, min_w: float) -> void:
	handle.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	handle.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_rdrag[title] = {"press": handle.get_global_mouse_position().x, "start": width_of(title, default_w)}
			else:
				if _rdrag.has(title):
					save_saved()
				_rdrag.erase(title)
		elif ev is InputEventMouseMotion and _rdrag.has(title):
			var d: Dictionary = _rdrag[title]
			set_width(title, d["start"] + handle.get_global_mouse_position().x - d["press"], min_w))


## Step 3c: every card can be resized by a grip at its bottom-right. The size is the BODY size (pixels); flow
## bodies (UNITS, STRUCTURES) only use the width and re-flow their buttons, the message log uses both.
var body_sizes := {}   # title -> Vector2 (pixels), only for cards Tim has resized
var _bz := {}          # title -> {body, min, use_h, def}
var _zdrag := {}       # title -> {press, start}


func register_resize(title: String, body: Control, grip: Control, min_size: Vector2, use_h: bool, def: Vector2) -> void:
	_bz[title] = {"body": body, "min": min_size, "use_h": use_h, "def": def, "grip": grip}
	grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	grip.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and ev.double_click:
				_zdrag.erase(title)
				fit_to_contents(title)
			elif ev.pressed:
				_zdrag[title] = {"press": grip.get_global_mouse_position(), "start": body_size_of(title)}
			else:
				if _zdrag.has(title):
					save_saved()
				_zdrag.erase(title)
		elif ev is InputEventMouseMotion and _zdrag.has(title):
			var d: Dictionary = _zdrag[title]
			set_body_size(title, d["start"] + grip.get_global_mouse_position() - d["press"]))
	register_edge(title, cards[title]["card"] if cards.has(title) else body, use_h,
		func(): return body_size_of(title), func(v: Vector2): set_body_size(title, v))
	var k := "size:" + title
	if saved.is_empty() and persist:
		load_saved()
	if saved.has(k):
		call_deferred("set_body_size", title, Vector2(saved[k][0] * win().x, saved[k][1] * win().y))


## Edge resize zones: the right and bottom EDGE px of a resizable card (and the right edge of the top bar) also
## resize it, so Tim does not have to hit the small grip. Cards ignore the mouse, so this works from _input.
const EDGE := 6.0
const GRIP := 16.0
var _edges := {}   # title -> {ctrl, use_h, get: Callable -> Vector2, set: Callable(Vector2)}
var _edrag := {}   # {title, press, start} while an edge drag runs


func register_edge(title: String, ctrl: Control, use_h: bool, getter: Callable, setter: Callable) -> void:
	_edges[title] = {"ctrl": ctrl, "use_h": use_h, "get": getter, "set": setter}


## Which edge zone is under pos ("" = none). The top-most (last registered, visible) wins.
func edge_hit(pos: Vector2) -> String:
	var hit := ""
	for t in _edges:
		var c: Control = _edges[t]["ctrl"]
		if not is_instance_valid(c) or not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		if not r.has_point(pos):
			continue
		if pos.x >= r.end.x - EDGE or (_edges[t]["use_h"] and pos.y >= r.end.y - EDGE):
			hit = t
	return hit


func edge_press(pos: Vector2) -> bool:
	var t := edge_hit(pos)
	if t == "":
		return false
	_edrag = {"title": t, "press": pos, "start": _edges[t]["get"].call()}
	return true


func edge_motion(pos: Vector2) -> bool:
	if _edrag.is_empty():
		return false
	var e: Dictionary = _edges[_edrag["title"]]
	var want: Vector2 = _edrag["start"] + pos - _edrag["press"]
	e["set"].call(want)
	return true


func edge_release() -> bool:
	if _edrag.is_empty():
		return false
	_edrag = {}
	save_saved()
	return true


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			if edge_press(ev.position):
				get_viewport().set_input_as_handled()
		elif edge_release():
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion:
		if edge_motion(ev.position):
			get_viewport().set_input_as_handled()


func body_size_of(title: String) -> Vector2:
	if body_sizes.has(title):
		return body_sizes[title]
	var z: Dictionary = _bz[title]
	var b: Control = z["body"]
	return Vector2(maxf(b.size.x, z["def"].x), maxf(b.size.y, z["def"].y))


## Clamps between the minimum and the window, applies it and (when the card floats) shrinks/grows the card to fit.
func set_body_size(title: String, want: Vector2) -> void:
	if not _bz.has(title):
		return
	var z: Dictionary = _bz[title]
	var w := win()
	var sz := Vector2(clampf(want.x, z["min"].x, maxf(z["min"].x, w.x)), clampf(want.y, z["min"].y, maxf(z["min"].y, w.y)))
	if is_docked(title):   # a docked card never widens the column beyond DOCK_MAX_W
		sz.x = minf(sz.x, maxf(z["min"].x, DOCK_MAX_W))
	if not z["use_h"]:
		sz.y = 0.0
	body_sizes[title] = sz
	var b: Control = z["body"]
	b.custom_minimum_size = Vector2(sz.x, sz.y) if z["use_h"] else Vector2(sz.x, b.custom_minimum_size.y)
	saved["size:" + title] = [sz.x / maxf(w.x, 1.0), sz.y / maxf(w.y, 1.0)]
	_apply_scale(title)
	if is_docked(title):
		call_deferred("_refit_dock")   # the column may need to widen/narrow; keep its right edge on the window
	if is_free(title):
		var card: Control = cards[title]["card"]
		card.size = Vector2.ZERO   # clamps up to the new minimum
		card.set_deferred("size", Vector2.ZERO)


## #129 step 5: "Fit to contents" = the card's natural size, where all text is at its normal readable scale.
func fit_to_contents(title: String) -> void:
	reset_body_size(title)
	save_saved()


func reset_body_size(title: String) -> void:
	if not _bz.has(title):
		return
	var z: Dictionary = _bz[title]
	body_sizes.erase(title)
	saved.erase("size:" + title)
	_apply_scale(title)
	var b: Control = z["body"]
	b.custom_minimum_size = Vector2(z["def"].x, z["def"].y if z["use_h"] else 0.0)
	if is_free(title):
		cards[title]["card"].size = Vector2.ZERO


## Step 4: panels can overlap, so a pressed header brings its card to the front; each card also has an opacity
## (100/75/50/25 %) and can be hidden. Hidden cards always come back with show_all() or "Reset all panels".
const OPACITIES := [1.0, 0.75, 0.5, 0.25]
var on_menu := Callable()   # hud sets this to open the right-click menu; without it right-click resets


func bring_to_front(title: String) -> void:
	if is_free(title):
		free_layer.move_child(cards[title]["card"], -1)


func opacity_of(title: String) -> float:
	return clampf(saved["opacity:" + title][0], 0.25, 1.0) if saved.has("opacity:" + title) else 1.0


func set_opacity(title: String, a: float) -> void:
	if not cards.has(title):
		return
	a = clampf(a, 0.25, 1.0)
	cards[title]["card"].modulate.a = a
	if a >= 1.0:
		saved.erase("opacity:" + title)
	else:
		saved["opacity:" + title] = [a, 0.0]
	save_saved()


func is_hidden(title: String) -> bool:
	return saved.has("hidden:" + title)


## Card-machinery tests use the retired cards as their examples: bring them back.
func unretire() -> void:
	retired.clear()
	for t in RETIRED:
		if cards.has(t):
			cards[t]["card"].visible = not is_hidden(t)


func set_hidden(title: String, hide: bool) -> void:
	if not cards.has(title):
		return
	cards[title]["card"].visible = not hide and not title in retired
	if hide:
		saved["hidden:" + title] = [1.0, 0.0]
	else:
		saved.erase("hidden:" + title)
	save_saved()


func hidden_titles() -> Array:
	var out := []
	for t in cards.keys():
		if is_hidden(t):
			out.append(t)
	return out


func show_all() -> void:
	for t in hidden_titles():
		set_hidden(t, false)


func reset_look(title: String) -> void:
	if not cards.has(title):
		return
	cards[title]["card"].modulate.a = 1.0
	cards[title]["card"].visible = not title in retired
	saved.erase("opacity:" + title)
	saved.erase("hidden:" + title)
	save_saved()


func _apply_look(title: String) -> void:
	if not cards.has(title):
		return
	cards[title]["card"].modulate.a = opacity_of(title)
	cards[title]["card"].visible = not is_hidden(title) and not title in retired


## #127: contents scale with the card. Factor = body size / default size (smaller side for tall cards, width only
## for cards that re-flow), clamped to 0.5-2.0. Original font sizes and minimum sizes are remembered once (meta) and
## re-applied times the factor, only when the factor changed, so there is no feedback loop with the resize.
const SCALE_MIN := 0.5
const SCALE_MAX := 2.0
const MIN_FONT := 10   # #129 step 5: scaled card text never gets smaller than this
var scales := {}   # title -> factor in effect


func scale_on(title: String) -> bool:
	return not saved.has("noscale:" + title)


func set_scale_on(title: String, on: bool) -> void:
	if on:
		saved.erase("noscale:" + title)
	else:
		saved["noscale:" + title] = [1.0, 0.0]
	_apply_scale(title)
	save_saved()


func scale_of(title: String) -> float:
	return scales.get(title, 1.0)


func wanted_scale(title: String) -> float:
	if not _bz.has(title) or not scale_on(title) or not body_sizes.has(title):
		return 1.0
	var z: Dictionary = _bz[title]
	var sz: Vector2 = body_sizes[title]
	var ref_w: float = z["def"].x if z["def"].x > 0.0 else 300.0   # cards without a fixed default width: assume 300 px
	var f: float = sz.x / ref_w
	if z["use_h"] and z["def"].y > 0.0:
		f = minf(f, sz.y / z["def"].y)
	return clampf(f, SCALE_MIN, SCALE_MAX)


func _apply_scale(title: String) -> void:
	if not _bz.has(title):
		return
	var f := wanted_scale(title)
	if absf(f - scales.get(title, 1.0)) < 0.01:
		return
	scales[title] = f
	_scale_node(_bz[title]["body"], f)


func _scale_node(n: Node, f: float) -> void:
	for c in n.get_children():
		if c is Control:
			var ctl: Control = c
			if not ctl.has_meta("base_min"):
				ctl.set_meta("base_min", ctl.custom_minimum_size)
				if ctl is Button or ctl is Label or ctl is RichTextLabel:
					ctl.set_meta("base_font", ctl.get_theme_font_size("font_size" if not ctl is RichTextLabel else "normal_font_size"))
			var bm: Vector2 = ctl.get_meta("base_min")
			if bm != Vector2.ZERO:
				ctl.custom_minimum_size = bm * f
			if ctl.has_meta("base_font"):
				var fs := maxi(MIN_FONT, roundi(int(ctl.get_meta("base_font")) * f))
				ctl.add_theme_font_size_override("normal_font_size" if ctl is RichTextLabel else "font_size", fs)
		_scale_node(c, f)
