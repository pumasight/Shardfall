# Shardfall - GPL-3.0-or-later
## Job visual #156 (1b): the short mission briefing shown when a mission starts (after New game / a level pick).
## Shows the mission name, the goal, the lose condition and the one-line lesson over the paused world.
## Enter, Space, Esc or the Start button begins; display only (the sim waits, nothing else changes).
extends CanvasLayer

signal closed

const Pal = preload("res://scripts/art_palette.gd")
const ObjectiveScript = preload("res://scripts/objective.gd")
const EnemyPlansScript = preload("res://scripts/enemy_plans.gd")
const FADE_S := 0.4

var root: Control
var _was_paused := false
var _closing := false


func build(level: Dictionary) -> void:
	layer = 127
	_was_paused = G.paused
	G.paused = true
	var d: Dictionary = ObjectiveScript.describe(level, G)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.modulate.a = 0.0   # starts invisible: no flash of unstyled UI
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(Pal.UI_BG, 0.78)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)
	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = -300.0
	col.offset_right = 300.0
	col.offset_top = -240.0
	col.offset_bottom = 240.0
	col.add_theme_constant_override("separation", 12)
	root.add_child(col)
	var head := Label.new()
	var id := int(level.get("id", 0))
	head.text = "TACTICS DRILL" if id >= 101 else (("MISSION %d" % id) if id > 0 else "SKIRMISH")
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", Pal.STEEL_WORN)
	col.add_child(head)
	col.add_child(_label(str(d["title"]), 44, Pal.GLOW_ORANGE, true))
	var rule := ColorRect.new()
	rule.color = Pal.GLOW_CYAN
	rule.custom_minimum_size = Vector2(0, 3)
	col.add_child(rule)
	col.add_child(_label("Goal: " + str(d["goal"]), 20, Color.WHITE, false))
	col.add_child(_label(str(d["lose"]).replace("You lose if ", "You lose if: "), 16, Pal.STEEL_LIGHT, false))
	var mine: String = EnemyPlansScript.start_text(level, 0)
	var theirs: String = EnemyPlansScript.start_text(level, 1)
	if theirs != "":   # #205: say what the enemy starts with, so a ready-made enemy base is not a surprise
		col.add_child(_label("You start with: " + mine, 15, Pal.STEEL_LIGHT, false))
		col.add_child(_label("Enemy starts with: " + theirs + ". It pays and builds under the same rules as you.", 15, Pal.GLOW_ORANGE, false))
	var lesson := str(level.get("lesson", ""))
	if lesson != "":
		col.add_child(_label("Lesson: " + lesson, 20, Pal.GLOW_CYAN, false))
	if str(level.get("stage", "")) != "":
		col.add_child(_label("Warfare lesson: " + str(level["stage"]), 16, Pal.STEEL_LIGHT, false))
	# Tactics drills (#182): the principle card shows once, then is remembered (tips.cfg).
	var card := str(level.get("card", ""))
	if card != "" and not preload("res://scripts/tips.gd").seen(preload("res://scripts/drills.gd").card_key(id)):
		col.add_child(_label("The idea: " + card, 17, Color.WHITE, false))
		preload("res://scripts/tips.gd").mark(preload("res://scripts/drills.gd").card_key(id))
	if str(d.get("next", "")) != "":
		col.add_child(_label(str(d["next"]), 18, Pal.GLOW_YELLOW, false))
	var hill_note: String = G.HighView.map_note() if G.HighView.on() else ""
	if hill_note != "":
		col.add_child(_label(hill_note, 16, Pal.GLOW_YELLOW, false))
	var start := Button.new()
	start.text = "Start  (Enter)"
	start.custom_minimum_size = Vector2(220, 44)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", 22)
	_style(start)
	start.tooltip_text = "Begin the mission (Enter)."
	start.pressed.connect(close)
	col.add_child(start)
	start.grab_focus()
	if G.hud != null:
		G.hud.visible = false
	create_tween().tween_property(root, "modulate:a", 1.0, FADE_S)


func _label(text: String, size: int, color: Color, outline: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", Pal.STEEL_DARK)
		l.add_theme_constant_override("outline_size", 8)
	return l


func _style(b: Button) -> void:
	for pair in [["normal", Pal.UI_BG], ["hover", Pal.UI_BG.lightened(0.12)], ["pressed", Pal.UI_BG.darkened(0.3)], ["focus", Pal.UI_BG.lightened(0.12)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = pair[1]
		sb.set_corner_radius_all(4)
		sb.set_border_width_all(2)
		sb.border_color = Pal.GLOW_CYAN if pair[0] in ["hover", "focus"] else Pal.UI_ACCENT
		b.add_theme_stylebox_override(pair[0], sb)
	b.add_theme_color_override("font_color", Pal.UI_ACCENT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	G.paused = _was_paused
	if G.hud != null:
		G.hud.visible = true
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, FADE_S)
	tw.tween_callback(queue_free)
