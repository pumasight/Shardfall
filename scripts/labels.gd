# Shardfall - GPL-3.0-or-later
# Job change #139: readable world-space text. One helper draws a dark pill behind the text (so it reads on sand,
# grass and snow alike), scales the font with camera zoom inside limits, and nudges a label down when it would
# overlap another label or a HUD card. Also holds the F4 choice "all / selected / off". Visual only.
extends RefCounted

const MODES := ["all", "selected", "off"]
const MIN_FONT := 14
const MAX_FONT := 22
const PILL_BG := Color(0.05, 0.07, 0.1, 0.78)

static var _placed: Array = []   # rects used this frame (screen px)
static var _frame := -1


static func mode() -> String:
	var m := str(G.Features.load_state().get("label_mode", "all"))
	return m if m in MODES else "all"


static func next_mode(cur: String) -> String:
	return MODES[(MODES.find(cur) + 1) % MODES.size()]


static func cycle() -> String:
	var d: Dictionary = G.Features.load_state()
	d["label_mode"] = next_mode(mode())
	G.Features.save_state(d)
	return d["label_mode"]


## Font size from the camera distance: closer = larger, clamped. `base` is the size at the middle zoom.
static func font_size(base: int, cam_dist: float) -> int:
	var k := clampf(40.0 / maxf(cam_dist, 1.0), 0.8, 1.35)
	return clampi(roundi(base * k), MIN_FONT, MAX_FONT)


## Call once per overlay draw: forgets last frame's label rects and records HUD card rects as keep-out areas.
static func begin_frame(hud) -> void:
	_placed.clear()
	var pl = hud.get("panel_layout") if hud != null else null
	if pl != null and "cards" in pl:
		for t in pl.cards:
			var c: Control = pl.cards[t]["card"]
			if is_instance_valid(c) and c.is_visible_in_tree():
				_placed.append(c.get_global_rect().grow(4.0))


## Tim 2026-12-24: Alt+N hides unit and squad names when the screen gets busy (display only).
static var names_on := true


## Draws `text` in a pill whose left edge starts at `at` (or ends at `left_edge` when the right side is taken). Returns the rect used. Stacks down (then up) past used rects.
static func pill(canvas: CanvasItem, font: Font, at: Vector2, text: String, fsize: int, col := Color.WHITE, view := Rect2(), left_edge := -1.0) -> Rect2:
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	var r := Rect2(at - Vector2(0.0, ts.y * 0.5 + 3.0), ts + Vector2(12.0, 6.0))
	if view.size.x > 0.0:
		r.position.x = clampf(r.position.x, view.position.x + 2.0, maxf(view.end.x - r.size.x - 2.0, view.position.x))
	if _hits(r) and left_edge >= 0.0:   # no room on the right (HUD card / other label): try the left of the marker
		var rl := r
		rl.position.x = left_edge - r.size.x
		if not _hits(rl):
			r = rl
	var tries := 0
	while tries < 12 and _hits(r):
		r.position.y += r.size.y + 2.0
		tries += 1
	if tries >= 12:   # crowded: stay put but fade
		col.a *= 0.5
	canvas.draw_rect(r, PILL_BG, true)
	canvas.draw_rect(r, Color(1, 1, 1, 0.18), false, 1.0)
	canvas.draw_string(font, r.position + Vector2(6.0, 3.0 + ts.y * 0.8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
	_placed.append(r)
	return r


static func _hits(r: Rect2) -> bool:
	for p in _placed:
		if r.intersects(p):
			return true
	return false


## Text with a pill but no stacking (numbers over units etc.): dark backing only.
static func backed(canvas: CanvasItem, font: Font, at: Vector2, text: String, fsize: int, col := Color.WHITE) -> void:
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	canvas.draw_rect(Rect2(at - Vector2(4.0, ts.y * 0.8 + 1.0), ts + Vector2(8.0, 4.0)), PILL_BG, true)
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
