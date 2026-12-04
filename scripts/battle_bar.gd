# Shardfall - GPL-3.0-or-later
extends Control
## The balance bar and factor bars inside the BATTLE card (#134). Draws what battle.gd computed.

var battle: RefCounted = null
const BAR_H := 14.0
const ROW_H := 13.0


func _init() -> void:
	custom_minimum_size = Vector2(200, BAR_H + 6.0 + 3.0 * ROW_H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	# red -> grey -> green track
	var steps := 24
	for i in steps:
		var t := float(i) / float(steps - 1)
		var c := Color(0.85, 0.25, 0.22).lerp(Color(0.45, 0.47, 0.5), clampf(t * 2.0, 0.0, 1.0)) if t < 0.5 \
			else Color(0.45, 0.47, 0.5).lerp(Color(0.3, 0.8, 0.35), (t - 0.5) * 2.0)
		draw_rect(Rect2(w * float(i) / steps, 0, w / steps + 1.0, BAR_H), c)
	draw_rect(Rect2(w * 0.5 - 1.0, 0, 2.0, BAR_H), Color(1, 1, 1, 0.5))   # the EVEN line
	if battle == null:
		return
	var x: float = w * (float(battle.score) + 1.0) * 0.5
	draw_rect(Rect2(x - 3.0, -2.0, 6.0, BAR_H + 4.0), Color(1, 1, 1))
	var y := BAR_H + 6.0
	for pair in battle.top_factors():
		var v: float = pair[1]
		var unk: bool = battle.unknown.has(pair[0])
		var half := w * 0.5 - 56.0
		var cx := 56.0 + half
		draw_string(ThemeDB.fallback_font, Vector2(0, y + 10.0), str(battle.FACTOR_NAMES[pair[0]]), HORIZONTAL_ALIGNMENT_LEFT, 54.0, 10, Color(0.8, 0.85, 0.9))
		draw_rect(Rect2(56.0, y + 2.0, half * 2.0, 6.0), Color(0.2, 0.22, 0.26))
		if unk:
			draw_string(ThemeDB.fallback_font, Vector2(cx - 12.0, y + 10.0), "?", HORIZONTAL_ALIGNMENT_CENTER, 24.0, 10, Color(0.9, 0.8, 0.4))
		elif v >= 0.0:
			draw_rect(Rect2(cx, y + 2.0, half * v, 6.0), Color(0.3, 0.8, 0.35))
		else:
			draw_rect(Rect2(cx + half * v, y + 2.0, -half * v, 6.0), Color(0.85, 0.25, 0.22))
		y += ROW_H
