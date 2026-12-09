# Shardfall - GPL-3.0-or-later
## Job visual #156 (1): the title screen shown on a normal launch (never in tests, replays or screenshots).
## It sits on top of the paused world, fades in, drifts the camera slowly and offers six entries.
## It only reports which entry was pressed (signal `chosen`); main.gd decides what each one does.
extends CanvasLayer

signal chosen(what: String)

const Pal = preload("res://scripts/art_palette.gd")
const ENTRIES := [
	["new", "New game"], ["continue", "Continue"], ["skirmish", "Skirmish"],
	["options", "Options"], ["tests", "Test objectives"], ["credits", "Credits"], ["quit", "Quit"],
]
const ENTRY_HINTS := {
	"new": "Start the mission chosen in the list below (the next unfinished training mission by default).",
	"continue": "Load your quick save.",
	"skirmish": "Play a free game on a map of your choice.",
	"options": "Display, sound and gameplay options.",
	"tests": "Things to play and check in this build. Pass or Broken for each; passed ones go away.",
	"credits": "Who made the art, sound and code.",
	"quit": "Close Shardfall.",
}
const FADE_S := 0.6          # fade in and out
const DRIFT_RADIUS := 6.0    # metres the camera wanders while the title is up
const DRIFT_SPEED := 0.12    # radians per second

var root: Control
var buttons := {}
var mission_id := -1          # the mission the dropdown under New game has selected
var mission_pick: OptionButton
var credits_box: PanelContainer
var _cam_home := Vector3.ZERO
var _t := 0.0
var _closing := false
var _was_paused := false


func build(can_continue: bool) -> void:
	layer = 128
	_was_paused = G.paused
	G.paused = true   # the sim waits behind the title: nothing moves or fights until a choice is made
	if G.hud != null:
		G.hud.visible = false   # the cards and banners stay hidden until the title closes
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.modulate.a = 0.0   # starts invisible: no flash of unstyled UI
	add_child(root)
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(Pal.UI_BG, 0.25), Color(Pal.UI_BG, 0.9)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP   # the world behind is not clickable
	root.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = -240.0
	col.offset_right = 240.0
	col.offset_top = -300.0
	col.offset_bottom = 340.0
	col.add_theme_constant_override("separation", 10)
	root.add_child(col)
	col.add_child(_logo())
	var rule := ColorRect.new()
	rule.color = Pal.GLOW_CYAN
	rule.custom_minimum_size = Vector2(0, 3)
	col.add_child(rule)
	var tag := Label.new()
	tag.text = "COMMAND  THE  CRYSTAL  WAR"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 16)
	tag.add_theme_color_override("font_color", Pal.STEEL_WORN)
	col.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	col.add_child(gap)
	for e in ENTRIES:
		var b := Button.new()
		b.text = e[1]
		b.custom_minimum_size = Vector2(240, 44)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 22)
		_style(b, e[0] == "new")
		if e[0] == "continue" and not can_continue:
			b.disabled = true
			b.tooltip_text = "No quick save yet. Save with F5 during a game."
		if e[0] == "skirmish" and not preload("res://scripts/training.gd").available(0):
			b.disabled = true
			b.tooltip_text = preload("res://scripts/training.gd").why_locked(0)
		if e[0] == "tests":   # #203: the count of open objectives, steady text
			var n: int = preload("res://scripts/test_objectives.gd").open_count()
			if n > 0:
				b.text = "Test objectives  (%d to test)" % n
				b.custom_minimum_size = Vector2(300, 44)
		if b.tooltip_text == "":
			b.tooltip_text = ENTRY_HINTS.get(e[0], "")
		var key: String = e[0]
		b.pressed.connect(func(): _pick(key))
		col.add_child(b)
		buttons[key] = b
		if key == "new":
			col.add_child(_mission_dropdown())
	var foot := Label.new()
	foot.text = "GPL-3.0-or-later  |  F1 in game: controls"
	foot.add_theme_font_size_override("font_size", 13)
	foot.add_theme_color_override("font_color", Pal.STEEL_LIGHT)
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 16.0
	foot.offset_top = -28.0
	root.add_child(foot)
	if G.cam != null:
		_cam_home = G.cam.position
	create_tween().tween_property(root, "modulate:a", 1.0, FADE_S)
	buttons["new" if can_continue == false else "continue"].grab_focus()


## Mission selector under New game: every mission, locked ones greyed out; any unlocked one can be replayed.
func _mission_dropdown() -> OptionButton:
	var T = preload("res://scripts/training.gd")
	var Lv = preload("res://scripts/levels.gd")
	mission_pick = OptionButton.new()
	mission_pick.custom_minimum_size = Vector2(240, 34)
	mission_pick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mission_pick.add_theme_font_size_override("font_size", 16)
	mission_pick.tooltip_text = "Pick any mission you have unlocked, including ones you have already won."
	var ids: Array = Lv.ids()
	ids.sort()
	var want: int = T.next_unwon()
	if want <= 0:
		want = preload("res://scripts/mission_memory.gd").get_last(1)
	if not ids.has(want):
		want = int(ids[0])
	for lid in ids:
		var lv: Dictionary = Lv.get_level(int(lid))
		var idx := mission_pick.item_count
		mission_pick.add_item("L%d  %s%s" % [int(lid), str(lv.get("name", "")), "  (won)" if T.won(int(lid)) else ""], int(lid))
		if not T.available(int(lid)):
			mission_pick.set_item_disabled(idx, true)
		if int(lid) == want:
			mission_pick.select(idx)
			mission_id = int(lid)
	# Tactics drills (#182): single missions, never locked, after the campaign list.
	var Dr = preload("res://scripts/drills.gd")
	mission_pick.add_item("--- Tactics drills ---", -1)
	mission_pick.set_item_disabled(mission_pick.item_count - 1, true)
	for did in Dr.ids():
		mission_pick.add_item("D%d  %s%s" % [int(did) - 100, str(Dr.get_level(int(did)).get("name", "")), "  (won)" if T.won(int(did)) else ""], int(did))
	mission_pick.item_selected.connect(func(i: int): mission_id = mission_pick.get_item_id(i))
	return mission_pick


## The wordmark is code, not an image: big orange letters with a dark outline and a soft cyan glow shard each side.
func _logo() -> Control:
	var l := Label.new()
	l.text = "SHARDFALL"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 84)
	l.add_theme_color_override("font_color", Pal.GLOW_ORANGE)
	l.add_theme_color_override("font_outline_color", Pal.STEEL_DARK)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 4)
	return l


func _style(b: Button, primary: bool) -> void:
	var edge: Color = Pal.UI_ACCENT if primary else Pal.STEEL_MID
	for pair in [["normal", Pal.UI_BG], ["hover", Pal.UI_BG.lightened(0.12)], ["pressed", Pal.UI_BG.darkened(0.3)],
			["focus", Pal.UI_BG.lightened(0.12)], ["disabled", Color(Pal.UI_BG, 0.6)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = pair[1]
		sb.set_corner_radius_all(4)
		sb.set_border_width_all(2)
		sb.border_color = Pal.GLOW_CYAN if pair[0] in ["hover", "focus"] else edge
		if pair[0] == "disabled":
			sb.border_color = Pal.STEEL_DARK
		b.add_theme_stylebox_override(pair[0], sb)
	b.add_theme_color_override("font_color", Pal.UI_ACCENT if primary else Pal.STEEL_WORN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Pal.STEEL_MID)


func _pick(what: String) -> void:
	if what == "credits":
		_toggle_credits()
		return
	chosen.emit(what)


func _toggle_credits() -> void:
	if credits_box != null:
		credits_box.visible = not credits_box.visible
		return
	credits_box = PanelContainer.new()
	credits_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_box.offset_left = 160.0
	credits_box.offset_right = -160.0
	credits_box.offset_top = 80.0
	credits_box.offset_bottom = -80.0
	var v := VBoxContainer.new()
	credits_box.add_child(v)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var t := Label.new()
	var f := FileAccess.open("res://assets/CREDITS.txt", FileAccess.READ)
	t.text = f.get_as_text() if f != null else "Credits: see assets/CREDITS.txt"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(700, 0)
	sc.add_child(t)
	var back := Button.new()
	back.text = "Back"
	back.tooltip_text = "Return to the menu."
	back.pressed.connect(func(): credits_box.visible = false)
	v.add_child(back)
	root.add_child(credits_box)


## Slow circular camera drift around where the camera started, so the world behind looks alive.
func _process(dt: float) -> void:
	_t += dt
	if G.cam != null and not _closing and root.visible and _cam_home != Vector3.ZERO:
		G.cam.position = _cam_home + Vector3(cos(_t * DRIFT_SPEED), 0.0, sin(_t * DRIFT_SPEED)) * DRIFT_RADIUS
	if Input.is_action_just_pressed("ui_cancel") and credits_box != null and credits_box.visible:
		credits_box.visible = false


## Options / mission list sit on the HUD's right panel: show the HUD, hide the title, keep the game paused.
func suspend() -> void:
	root.visible = false
	if G.hud != null:
		G.hud.visible = true


## The page was closed: bring the title back (HUD hidden again).
func resume() -> void:
	root.visible = true
	root.modulate.a = 1.0
	if G.hud != null:
		G.hud.visible = false
	buttons["continue" if not buttons["continue"].disabled else "new"].grab_focus()


## Fades out, puts the camera back, then frees itself.
func close() -> void:
	if _closing:
		return
	_closing = true
	G.paused = _was_paused
	if G.hud != null:
		G.hud.visible = true
	if G.cam != null and _cam_home != Vector3.ZERO:
		G.cam.position = _cam_home
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, FADE_S * 0.6)
	tw.tween_callback(queue_free)
