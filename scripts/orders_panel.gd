# Shardfall - GPL-3.0-or-later
## Job change #187b: the ORDERS card (body). Shows the orders list of the selected units: one row per post, drag a
## row onto another to reorder, X deletes it. Buttons: next post kind, how it ends, Insert at top, Clear.
## Every edit goes through G.issue (modes remove / reorder / clear), so the AI, replays and tests share the path.
## Shown while a selected player unit has a list or a post kind is armed. Rows are rebuilt only when the text changes.
extends VBoxContainer

var main   # main.gd
var shown := false
var _rows: VBoxContainer
var _info: Label
var _sig := ""
var _kind_btn: Button
var _end_btn: Button
var _top_btn: Button


## One draggable row: the post text and a delete button.
class Row extends HBoxContainer:
	var panel
	var idx := 0

	func _get_drag_data(_at: Vector2):
		var l := Label.new()
		l.text = "  post %s  " % G.OrdersList.label(idx)
		set_drag_preview(l)
		return {"orders_i": idx}

	func _can_drop_data(_at: Vector2, data) -> bool:
		return data is Dictionary and data.has("orders_i")

	func _drop_data(_at: Vector2, data) -> void:
		panel.reorder(int(data["orders_i"]), idx)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(230, 0)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 12)
	_info.add_theme_color_override("font_color", Color(0.75, 0.85, 0.9))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(220, 0)
	add_child(_info)
	_rows = VBoxContainer.new()
	add_child(_rows)
	var r1 := HBoxContainer.new()
	add_child(r1)
	_kind_btn = _btn(r1, "Add: -", func(): main.orders_next_kind(), "Next kind of post to add by right-click: Hold, High ground, Defend, Move, Attack-move, Wait, Guard, Patrol, Retreat. Key {.")
	_end_btn = _btn(r1, "Ends: never", func(): main.orders_next_end(), "How the next post ends: never, after 20 s, when the area is clear, or when the unit is hurt. Key }.")
	var r2 := HBoxContainer.new()
	add_child(r2)
	_top_btn = _btn(r2, "Insert at top", func(): main.orders_top = not main.orders_top, "Toggle: new posts go to the top of the list and are worked first (same as holding Alt).")
	_top_btn.toggle_mode = true
	_btn(r2, "Clear", func(): _clear(), "Remove every post from the selected units. Shift+{ does the same.")


func _btn(row: HBoxContainer, t: String, cb: Callable, tip: String) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	row.add_child(b)
	return b


func units_with_lists() -> Array:
	var out: Array = []
	if main == null:
		return out
	for e in main.selected:
		if is_instance_valid(e) and e.get("team") == G.PLAYER and e.get("plan") is Array and not e.plan.is_empty():
			out.append(e)
	return out


func _selected_units() -> Array:
	return main.selected.filter(func(e): return is_instance_valid(e) and e.get("plan") is Array and e.team == G.PLAYER)


## Called every frame by hud.gd. Cheap: rebuilds only when the shown text changes.
func refresh() -> void:
	var lists := units_with_lists()
	shown = not lists.is_empty() or (main != null and main.orders_arm != "")
	if not shown:
		return
	_kind_btn.text = "Add: %s" % (G.OrdersList.LABELS[main.orders_arm] if main.orders_arm != "" else "-")
	_end_btn.text = "Ends: %s" % main.ORDERS_END_HINT[main.orders_end].replace("after ", "").replace("when the area is ", "").replace("when hurt below 50%", "hurt")
	_top_btn.set_pressed_no_signal(main.orders_top)
	var sig := ""
	var u = lists[0] if not lists.is_empty() else null
	var texts: Array = []
	if u != null:
		texts = G.OrdersList.describe(u)
		sig = "|".join(texts) + str(lists.size())
		if lists.size() > 1:
			for x in lists:
				sig += "%s:%d," % [x.kind, x.plan_i]
	if sig == _sig:
		return
	_sig = sig
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	if u == null:
		_info.text = "No posts yet. Right-click adds the armed post."
		return
	_info.text = "Posts of the %s%s. Drag a row to reorder." % [u.kind, "" if lists.size() == 1 else " (+%d more, edits apply to all)" % (lists.size() - 1)]
	for i in range(texts.size()):
		var row := Row.new()
		row.panel = self
		row.idx = i
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var l := Label.new()
		l.text = texts[i]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35) if i == u.plan_i else (Color(0.55, 0.6, 0.65) if i < u.plan_i else Color(0.8, 0.92, 1.0)))
		row.add_child(l)
		var x := Button.new()
		x.text = "X"
		x.tooltip_text = "Delete this post."
		x.focus_mode = Control.FOCUS_NONE
		x.pressed.connect(remove_post.bind(i))
		row.add_child(x)
		_rows.add_child(row)
	# several units: which post each one is on
	if lists.size() > 1:
		var l2 := Label.new()
		var parts: Array = []
		for x in lists:
			parts.append("%s %s" % [x.kind, G.OrdersList.label(mini(x.plan_i, x.plan.size() - 1))])
		l2.text = "On post: " + ", ".join(parts.slice(0, 6)) + (" ..." if parts.size() > 6 else "")
		l2.add_theme_font_size_override("font_size", 11)
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l2.custom_minimum_size = Vector2(220, 0)
		_rows.add_child(l2)


func remove_post(i: int) -> void:
	G.issue(G.PLAYER, {"type": "orders", "units": _selected_units(), "mode": "remove", "i": i})
	_sig = ""


func reorder(from: int, to: int) -> void:
	G.issue(G.PLAYER, {"type": "orders", "units": _selected_units(), "mode": "reorder", "i": from, "to": to})
	_sig = ""


func _clear() -> void:
	G.issue(G.PLAYER, {"type": "orders", "units": _selected_units(), "mode": "clear"})
	_sig = ""
