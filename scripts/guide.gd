# Shardfall - GPL-3.0-or-later
## Job visual #156 (2): guided first-level overlay. One step at a time, an arrow and a pulsing ring on the real thing
## to click, a short caption, "Skip" (Esc or button). Finishing or skipping is remembered (user://tips.cfg), so it shows once.
## Display only: it watches the game, never gives orders. F4 switch "tutorial_guide".
extends CanvasLayer

const Pal = preload("res://scripts/art_palette.gd")
const TipsScript = preload("res://scripts/tips.gd")
const KEY := "guide_level1"

var step := 0
var _t := 0.0
var _done_t := 0.0
var _start_pos := Vector3.ZERO
var _draw: Control
var _cap: Label
var _count: Label
var _skip: Button
var _panel: PanelContainer
var _fade := 0.0

## Each step: caption + what to point at. "done" is checked in _step_done().
const STEPS := [
	{"cap": "Press 1 to pick your first officer and his squad (or click one of his men).", "point": "trooper"},
	{"cap": "Now right-click the ground: the whole squad goes there.", "point": "ground"},
	{"cap": "Select the harvester, then right-click the crystals.", "point": "crystal"},
	{"cap": "Well done. Crystals are your income: collect enough to win.", "point": ""},
]


static func should_show(level: Dictionary) -> bool:
	return int(level.get("id", 0)) == 1 and G.Features.on("tutorial_guide") and not TipsScript.seen(KEY)


func build() -> void:
	layer = 100
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_left = -190
	_panel.offset_right = 190
	_panel.offset_top = 56
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Pal.UI_BG, 0.94)
	sb.set_border_width_all(2)
	sb.border_color = Pal.UI_ACCENT
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	_panel.add_child(col)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 12)
	_count.add_theme_color_override("font_color", Pal.STEEL_WORN)
	col.add_child(_count)
	_cap = Label.new()
	_cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cap.custom_minimum_size = Vector2(350, 0)
	_cap.add_theme_font_size_override("font_size", 18)
	col.add_child(_cap)
	_skip = Button.new()
	_skip.text = "Skip tutorial (Esc)"
	_skip.flat = true
	_skip.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_skip.add_theme_font_size_override("font_size", 12)
	_skip.add_theme_color_override("font_color", Pal.GLOW_CYAN)
	_skip.tooltip_text = "Hide the guided tutorial. It will not come back."
	_skip.pressed.connect(finish)
	col.add_child(_skip)
	_panel.modulate.a = 0.0
	add_child(_panel)
	_enter(0)


func _enter(i: int) -> void:
	step = i
	_t = 0.0
	_done_t = 0.0
	var u = _first("trooper")
	_start_pos = u.global_position if u != null else Vector3.ZERO
	_cap.text = STEPS[i]["cap"]
	_count.text = "STEP %d OF %d" % [i + 1, STEPS.size()]


func _first(kind: String):
	for u in G.units:
		if u.team == 0 and u.alive and u.kind == kind:
			return u
	return null


func _selected_kind(kind: String) -> bool:
	for u in get_parent().selected:
		if is_instance_valid(u) and u.alive and u.kind == kind:
			return true
	return false


func _step_done() -> bool:
	match step:
		0:
			return _selected_kind("trooper")
		1:
			for u in G.units:
				if u.team == 0 and u.alive and u.kind == "trooper" and (u.order == "move" or u.global_position.distance_to(_start_pos) > 2.0):
					return true
			return false
		2:
			for u in G.units:
				if u.team == 0 and u.alive and u.kind == "harvester" and (u.order == "harvest" or u.cargo > 0.0):
					return true
			return false
	return _done_t > 6.0


func _process(delta: float) -> void:
	_t += delta
	_fade = minf(_fade + delta * 2.5, 1.0)
	_panel.modulate.a = _fade
	if G.game_over:
		finish()
		return
	if not G.paused:
		if step < STEPS.size() - 1:
			if _step_done():
				_enter(step + 1)
		else:
			_done_t += delta
			if _done_t > 6.0:
				finish()
				return
	_draw.queue_redraw()


func _target() -> Variant:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var wp = null
	match str(STEPS[step]["point"]):
		"trooper":
			var u = _first("trooper")
			if u != null:
				wp = u.global_position
		"ground":
			var u = _first("trooper")
			if u != null:
				wp = u.global_position + Vector3(6, 0, -6)
		"crystal":
			var h = _first("harvester")
			var best = null
			var bd := 1e9
			for c in G.crystals:
				if is_instance_valid(c) and not c.is_wreck:
					var d: float = c.global_position.distance_to(h.global_position if h != null else Vector3.ZERO)
					if d < bd:
						bd = d
						best = c
			if best != null:
				wp = best.global_position
	if wp == null or cam.is_position_behind(wp):
		return null
	return cam.unproject_position(wp)


func _on_draw() -> void:
	var tp = _target()
	if tp == null:
		return
	var p: Vector2 = tp
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	_draw.draw_arc(p, 26.0 + 6.0 * pulse, 0.0, TAU, 40, Pal.GLOW_CYAN, 3.0, true)
	var bob := 6.0 * pulse
	var tip := p + Vector2(0, -40 - bob)
	_draw.draw_line(tip + Vector2(0, -40), tip, Pal.UI_ACCENT, 4.0, true)
	_draw.draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, -14), tip, tip + Vector2(9, -14)]), Pal.UI_ACCENT)


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE and not G.paused:
		finish()


func finish() -> void:
	TipsScript.mark(KEY)
	queue_free()
