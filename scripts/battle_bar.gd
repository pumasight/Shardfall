# Shardfall - GPL-3.0-or-later
extends Control
## Who is winning (#134), as a thin strip above the mini map (Tim 2026-12-24: no BATTLE card). Draws what battle.gd
## computed: red to green, a white marker, the verdict and its trend. Hover for the factors and the advice.

const BattleScript = preload("res://scripts/battle.gd")
var battle: RefCounted = null
var label := ""


func _init() -> void:
	custom_minimum_size = Vector2(230, 16)
	mouse_filter = Control.MOUSE_FILTER_STOP   # for the hover text


func refresh() -> void:
	var trend := "rising" if battle.trend >= BattleScript.TREND_EPS else ("falling" if battle.trend <= -BattleScript.TREND_EPS else "steady")
	label = "%s, %s" % [BattleScript.word(battle.score), trend]
	var out: Array = [label + ".", battle.line]
	for pair in battle.top_factors():
		var v := "? (not scouted)" if battle.unknown.has(pair[0]) else "%+d%%" % int(round(float(pair[1]) * 100.0))
		out.append("%s: %s" % [battle.FACTOR_NAMES[pair[0]], v])
	tooltip_text = "\n".join(out)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var grey := Color(0.45, 0.47, 0.5)
	var steps := 24
	for i in steps:
		var t := float(i) / float(steps - 1)
		var c := Color(0.85, 0.25, 0.22).lerp(grey, clampf(t * 2.0, 0.0, 1.0)) if t < 0.5 else grey.lerp(Color(0.3, 0.8, 0.35), (t - 0.5) * 2.0)
		draw_rect(Rect2(w * float(i) / steps, 0, w / steps + 1.0, size.y), c)
	if battle == null:
		return
	draw_rect(Rect2(w * (float(battle.score) + 1.0) * 0.5 - 2.0, 0, 4.0, size.y), Color(1, 1, 1))
	draw_string_outline(ThemeDB.fallback_font, Vector2(4.0, size.y - 4.0), label, HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 11, 4, Color.BLACK)
	draw_string(ThemeDB.fallback_font, Vector2(4.0, size.y - 4.0), label, HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 11, Color.WHITE)
