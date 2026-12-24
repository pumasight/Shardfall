# Shardfall - GPL-3.0-or-later
## Job change #68: command panel for ONE selected player building.
## Tim 2026-12-24: it floats on the map beside that building, and Alt+key runs its commands.
## It only reads game state and calls the same G.* functions the sidebar uses (cancel_unit, toggle_repeat),
## so there is one order path. Enemy buildings never get a panel (their info box is enough).
## Feature switch "bldpanel" (F4 list, default on). Rebuilt only when the shown state changes.
extends PanelContainer

var main          # main.gd: start_place(), mode, selected
var hud_ref       # hud.gd: message()
var _sig := ""
var _box: VBoxContainer
var _hot := {}   # keycode (with Alt) -> command
var _at = null   # the building the panel sits beside
var _hot_shift := {}   # Alt+Shift+number cancels what Alt+number builds
var _train_lbl: Label = null
const FONT := 12
const WIDTH := 270.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP   # a click on the panel is not a click on the map
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.1, 0.92)
	style.border_color = Color(1.0, 0.75, 0.45)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	_box = VBoxContainer.new()
	add_child(_box)


## Called every frame by hud.gd with the single selected building (or null).
func show_for(b) -> void:
	# hud.gd passes the single selection, often a unit: only buildings have a rally point.
	if b == null or not is_instance_valid(b) or not b.is_building or not b.alive or b.team != G.PLAYER \
			or not G.Features.on("bldpanel") or main == null:
		visible = false
		return
	visible = true
	_at = b
	var sig := _signature(b)
	if sig != _sig:
		_sig = sig
		_rebuild(b)
		reset_size()
	if _train_lbl != null and is_instance_valid(_train_lbl):
		_train_lbl.text = _training(b.kind)   # progress changes often: no rebuild, so a click is never lost
	_place()


## Just under the building, kept on the map part of the screen (never over the right-hand panel).
func _place() -> void:
	if _at == null or G.cam == null or G.cam.cam == null or not is_inside_tree():
		return
	var view := get_viewport_rect().size
	var sp: Vector2 = G.cam.cam.unproject_position(G.lifted(_at.position))
	var top: float = hud_ref.top_bar.get_global_rect().end.y + 6.0 if hud_ref != null and hud_ref.top_bar != null and hud_ref.top_bar.visible else 6.0
	var right: float = view.x - (hud_ref.side_width() if hud_ref != null else 0.0) - 6.0
	position = spot(sp, size, top, right, view.y)


static func spot(sp: Vector2, sz: Vector2, top: float, right: float, height: float) -> Vector2:
	return Vector2(clampf(sp.x - sz.x * 0.5, 6.0, maxf(6.0, right - sz.x)), clampf(sp.y + 45.0, top, maxf(top, height - sz.y - 6.0)))


## Alt+key while the panel is up. Returns true when the key was one of its commands.
func hotkey(code: int, shift := false) -> bool:
	var keys: Dictionary = _hot_shift if shift else _hot
	if not visible or not keys.has(code):
		return false
	keys[code].call()
	return true


func _signature(b) -> String:
	var q := ""
	var from: String = b.kind
	if G.queues[G.PLAYER].has(from):
		q = ",".join(G.queues[G.PLAYER][from])
	var can := ""   # which build buttons are usable (not the money itself: that changes all the time)
	for k in _makes(b.kind):
		can += "1" if G.can_train(G.PLAYER, k) and G.money[G.PLAYER] >= G.unit_cost(G.PLAYER, k) else "0"
	if b.kind == "hq":   # a new Power Plant or a used bunker slot changes what can be built
		for k in _buildable():
			can += "1" if G.can_build(G.PLAYER, k) else "0"
	return "%d|%s|%d|%s|%s|%s|%d|%s|%d|%d" % [b.get_instance_id(), b.kind, int(b.hp), q, str(b.rally),
		can + str(G.repeat_kind[G.PLAYER].get(from, "")), G.Fatigue.percent(G.PLAYER),
		str(G.Truce.active), _harvesters(), int(b.constructing)] + "|" + str(main.mode)


## The unit kinds this building can make in this mission, in sidebar order.
func _makes(from: String) -> Array:
	return G.UNIT_ORDER.filter(func(k): return G.UNITS[k]["from"] == from and G.Features.kind_on(k) and G.unlocked_for(G.PLAYER, k))


func _training(from: String) -> String:
	var q: Array = G.queues[G.PLAYER].get(from, [])
	if q.is_empty():
		return "Idle"
	return "Training %s   %d%%" % [G.UNITS[q[0]]["name"], int(G.progress[G.PLAYER].get(from, 0.0) * 100.0)]


func _harvesters() -> int:
	var n := 0
	for u in G.units:
		if u.team == G.PLAYER and u.kind == "harvester" and u.alive:
			n += 1
	return n


func _rebuild(b) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_hot = {}
	_hot_shift = {}
	_train_lbl = null
	_text("%s   HP %d / %d" % [b.stats["name"], int(b.hp), int(b.max_hp)])
	if b.constructing:
		_text("Under construction %d%%" % int(b.built * 100.0))
		return
	match b.kind:
		"hq":
			_hq(b)
		"barracks", "factory":
			_producer(b)
		"refinery":
			_text("Your harvesters: %d" % _harvesters())
		"bunker":
			_text("Bunker: holds a position and defends the area.")
		_:
			_text("Build from the Command Center; train at the Barracks or War Factory.")


func _hq(b) -> void:
	if G.unlocked_for(G.PLAYER, "bunker"):
		_text("Bunker slot this phase: %s" % ("free" if G.bunker_free(G.PLAYER) else "used"))
	if G.Features.on("fatigue"):
		_text("War fatigue: %d%%" % G.Fatigue.percent(G.PLAYER))
	_text("Truce: %s" % ("active" if G.Truce.active else "none"))
	_row()
	_btn("Jump to base", func(): G.cam.position = Vector3(b.position.x, G.cam.position.y, b.position.z))
	var grid := GridContainer.new()
	grid.columns = 2
	_box.add_child(grid)
	var n := 0
	for k in _buildable():
		var key := ""
		if n < 9:
			_hot[KEY_1 + n] = main.start_place.bind(k)
			key = "%d  " % (n + 1)
		n += 1
		var d: Dictionary = G.BUILDINGS[k]
		_btn("%sBuild %s $%d" % [key, d["name"], int(d["cost"])], main.start_place.bind(k), grid)
		var bt: Button = grid.get_child(grid.get_child_count() - 1)
		bt.disabled = not G.can_build(G.PLAYER, k)
		var req: String = d["req"]
		var need := "" if req == "" or G.count_buildings(G.PLAYER, req) > 0 else "Requires %s\n" % G.BUILDINGS[req]["name"]
		bt.tooltip_text = need + String(d.get("hint", ""))


## The buildings this mission allows, in the usual order.
func _buildable() -> Array:
	return G.BUILD_ORDER.filter(func(k): return G.Features.kind_on(k) and G.unlocked_for(G.PLAYER, k))


func _producer(b) -> void:
	var from: String = b.kind
	var q: Array = G.queues[G.PLAYER][from]
	_train_lbl = _text(_training(from))
	var grid := GridContainer.new()
	grid.columns = 2
	_box.add_child(grid)
	var n := 0
	for k in _makes(from):
		var key := ""
		if n < 9:
			_hot[KEY_1 + n] = train.bind(k)
			_hot_shift[KEY_1 + n] = cancel_one.bind(k)
			key = "%d  " % (n + 1)
		n += 1
		var count: int = q.count(k)
		_btn("%s%s $%d%s" % [key, G.UNITS[k]["name"], G.unit_cost(G.PLAYER, k), "  x%d" % count if count > 0 else ""], train.bind(k), grid)
		var bt: Button = grid.get_child(grid.get_child_count() - 1)
		bt.tooltip_text = String(G.UNITS[k].get("hint", ""))   # what the unit is for (was on the side card)
		bt.disabled = not G.can_train(G.PLAYER, k) or G.money[G.PLAYER] < G.unit_cost(G.PLAYER, k)
		bt.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				cancel_one(k))
	_text("Alt+number builds, add Shift (or right-click) to cancel")
	if not q.is_empty():
		var r := _row()
		var seen := {}
		for k in q:
			seen[k] = seen.get(k, 0) + 1
		for k in seen:
			_btn("Cancel %s x%d" % [G.UNITS[k]["name"], seen[k]], cancel_one.bind(k), r)
	var rr := _row()
	_hot[KEY_R] = set_rally
	_hot[KEY_X] = reset_rally.bind(b)
	_hot[KEY_P] = toggle_repeat.bind(from)
	_btn("Set rally point  [Alt+R]", set_rally, rr)
	_btn("Reset rally  [Alt+X]", reset_rally.bind(b), rr)
	var rep: String = G.repeat_kind[G.PLAYER][from]
	_btn("Repeat: %s  [Alt+P]" % ("on" if rep != "" else "off"), toggle_repeat.bind(from), rr)


# ---- actions (also used by the test through the buttons)

func train(kind: String) -> void:
	if hud_ref != null:
		hud_ref._train(kind)   # same path and messages as the sidebar button

func cancel_one(kind: String) -> void:
	if G.cancel_unit(G.PLAYER, kind):
		_say("%s cancelled" % G.UNITS[kind]["name"])


func set_rally() -> void:
	main.mode = "rally"
	_say("Click the ground to set the rally point")


func reset_rally(b) -> void:
	b.rally = b.exit_point()
	b.rally_custom = true
	_say("Rally point reset to the exit")


func toggle_repeat(from: String) -> void:
	_say(G.toggle_repeat(G.PLAYER, from))


func _say(t: String) -> void:
	if hud_ref != null:
		hud_ref.message(t)


# ---- small widget helpers

func _text(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", FONT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH, 0)
	_box.add_child(l)
	return l


func _row() -> HFlowContainer:   # wraps to the card width (#129 step 3)
	var h := HFlowContainer.new()
	_box.add_child(h)
	return h


func _btn(t: String, cb: Callable, row = null) -> void:
	var bt := Button.new()
	bt.text = t
	bt.add_theme_font_size_override("font_size", FONT)
	bt.focus_mode = Control.FOCUS_NONE
	bt.pressed.connect(cb)
	if row == null:
		row = _row()
	row.add_child(bt)
