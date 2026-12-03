# Shardfall - GPL-3.0-or-later
# Truce / war frame (Job change #73), a visual reminder of the state of the game.
extends Control
## A thin frame around the game window. Truce = dashed green (blue in the colourblind palette),
## war = solid red (orange in the colourblind palette). Shape differs too, so colour is not the only cue.
## It flashes once when the state changes, ignores the mouse, and hides behind the menus and at game end.
## Added to the HUD canvas right after the overlay, so the menu panels draw on top of it.

const BASE_WIDTH := 4.0
const DASH := 12.0
const GAP := 8.0
const FLASH_TIME := 1.0

## Set by hud.gd: the HUD (to read its menu panels).
var hud_ref
var state := ""        # "truce", "war" or "" (hidden)
var flash := 0.0       # 1.0 right after a change, fades to 0


func _ready() -> void:
	# Job change #99: anchors do not reliably follow the window under a CanvasLayer, so the frame
	# sizes itself from the viewport every frame (see fit_to_viewport) instead of using FULL_RECT.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	fit_to_viewport()
	step(delta)


## Cover the whole visible window (Tim saw it cover only the top-left part on a large window).
func fit_to_viewport() -> void:
	var vr := get_viewport().get_visible_rect().size
	if position != Vector2.ZERO:
		position = Vector2.ZERO
	if size != vr:
		size = vr


## One frame: work out the state, flash on a change, redraw. Tests call it directly.
func step(delta: float) -> void:
	flash = maxf(0.0, flash - delta)
	var now := state_now()
	if now != state:
		# Flash only between two visible states, not when the frame appears or hides.
		if state != "" and now != "":
			flash = FLASH_TIME
		state = now
	queue_redraw()


## "truce", "war", or "" when the frame should be hidden.
func state_now() -> String:
	if not G.Features.on("truce_border") or G.game_over or _menu_open():
		return ""
	return "truce" if G.Truce.active else "war"


func _menu_open() -> bool:
	if hud_ref == null:
		return false
	for p in [hud_ref.level_panel, hud_ref.features_panel, hud_ref.end_panel]:   # F1 help is a reference card, not a menu
		if p != null and p.visible:
			return true
	return hud_ref.result_page != null and hud_ref.result_page.visible   # #105: result page sits in the right panel


## Colour for a state. cb = colourblind palette (blue / orange).
func colour_for(st: String, cb: bool) -> Color:
	if st == "truce":
		return Color(0.1, 0.45, 0.95) if cb else Color(0.25, 0.9, 0.35)
	return Color(1.0, 0.65, 0.05) if cb else Color(0.95, 0.2, 0.15)


## Truce = dashed, war = solid (works in every palette).
func is_dashed(st: String) -> bool:
	return st == "truce"


func _draw() -> void:
	if state == "":
		return
	var s := G.Features.ui_scale()
	var w := BASE_WIDTH * s
	var col := colour_for(state, G.Features.colourblind())
	col.a = 0.75
	if flash > 0.0:   # the change flash: thicker and brighter for a moment
		w *= 2.0
		col = col.lerp(Color.WHITE, 0.5 * flash)
		col.a = 0.95
	var i := w * 0.5
	var p0 := Vector2(i, i)
	var p1 := Vector2(size.x - i, i)
	var p2 := Vector2(size.x - i, size.y - i)
	var p3 := Vector2(i, size.y - i)
	var dashed := is_dashed(state)
	_edge(p0, p1, col, w, dashed, s)
	_edge(p1, p2, col, w, dashed, s)
	_edge(p2, p3, col, w, dashed, s)
	_edge(p3, p0, col, w, dashed, s)


func _edge(a: Vector2, b: Vector2, col: Color, w: float, dashed: bool, s: float) -> void:
	if not dashed:
		draw_line(a, b, col, w)
		return
	var dir := b - a
	var length := dir.length()
	dir = dir / length
	var t := 0.0
	while t < length:
		var t2 := minf(t + DASH * s, length)
		draw_line(a + dir * t, a + dir * t2, col, w)
		t += (DASH + GAP) * s
