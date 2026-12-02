# Shardfall - GPL-3.0-or-later
## Job change #68: command panel for ONE selected player building, shown above the selection bar.
## It only reads game state and calls the same G.* functions the sidebar uses (cancel_unit, toggle_repeat),
## so there is one order path. Enemy buildings never get a panel (their info box is enough).
## Feature switch "bldpanel" (F4 list, default on). Rebuilt only when the shown state changes.
extends PanelContainer

var main          # main.gd: start_place(), mode, selected
var hud_ref       # hud.gd: message()
var _sig := ""
var _box: VBoxContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_PASS
	anchor_top = 1.0
	anchor_bottom = 1.0
	grow_vertical = Control.GROW_DIRECTION_BEGIN   # grows upward from the selection bar
	offset_left = 10
	offset_bottom = -56
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.1, 0.85)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)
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
	var sig := _signature(b)
	if sig != _sig:
		_sig = sig
		_rebuild(b)


func _signature(b) -> String:
	var q := ""
	var from: String = b.kind
	if G.queues[G.PLAYER].has(from):
		q = ",".join(G.queues[G.PLAYER][from])
	return "%d|%s|%d|%s|%s|%d|%d|%s|%d|%d" % [b.get_instance_id(), b.kind, int(b.hp), q, str(b.rally),
		int(G.progress[G.PLAYER].get(from, 0.0) * 10.0), G.Fatigue.percent(G.PLAYER),
		str(G.Truce.active), _harvesters(), int(b.constructing)] + "|" + str(main.mode)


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
			_text("Build and train from the sidebar.")


func _hq(b) -> void:
	_text("Bunker slot this phase: %s" % ("free" if G.bunker_free(G.PLAYER) else "used"))
	if G.Features.on("fatigue"):
		_text("War fatigue: %d%%" % G.Fatigue.percent(G.PLAYER))
	_text("Truce: %s" % ("active" if G.Truce.active else "none"))
	_row()
	_btn("Jump to base", func(): G.cam.position = Vector3(b.position.x, G.cam.position.y, b.position.z))
	var r := _row()
	for k in ["power", "refinery", "barracks", "factory", "bunker"]:
		if G.Features.kind_on(k):
			_btn("Build %s $%d" % [G.BUILDINGS[k]["name"], int(G.BUILDINGS[k]["cost"])], main.start_place.bind(k), r)


func _producer(b) -> void:
	var from: String = b.kind
	var q: Array = G.queues[G.PLAYER][from]
	if q.is_empty():
		_text("Idle. Train units from the sidebar.")
	else:
		_text("Training %s   %d%%" % [G.UNITS[q[0]]["name"], int(G.progress[G.PLAYER].get(from, 0.0) * 100.0)])
		var r := _row()
		var seen := {}
		for k in q:
			seen[k] = seen.get(k, 0) + 1
		for k in seen:
			_btn("Cancel %s x%d" % [G.UNITS[k]["name"], seen[k]], cancel_one.bind(k), r)
	var rr := _row()
	_btn("Set rally point", set_rally, rr)
	_btn("Reset rally", reset_rally.bind(b), rr)
	var rep: String = G.repeat_kind[G.PLAYER][from]
	_btn("Repeat: %s" % ("on" if rep != "" else "off"), toggle_repeat.bind(from), rr)


# ---- actions (also used by the test through the buttons)

func cancel_one(kind: String) -> void:
	if G.cancel_unit(G.PLAYER, kind):
		_say("%s cancelled" % G.UNITS[kind]["name"])


func set_rally() -> void:
	main.mode = "rally"
	_say("Click the ground to set the rally point")


func reset_rally(b) -> void:
	b.rally = b.exit_point()
	_say("Rally point reset to the exit")


func toggle_repeat(from: String) -> void:
	_say(G.toggle_repeat(G.PLAYER, from))


func _say(t: String) -> void:
	if hud_ref != null:
		hud_ref.message(t)


# ---- small widget helpers

func _text(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 14)
	_box.add_child(l)


func _row() -> HBoxContainer:
	var h := HBoxContainer.new()
	_box.add_child(h)
	return h


func _btn(t: String, cb: Callable, row = null) -> void:
	var bt := Button.new()
	bt.text = t
	bt.focus_mode = Control.FOCUS_NONE
	bt.pressed.connect(cb)
	if row == null:
		row = _row()
	row.add_child(bt)
