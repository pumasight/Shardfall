# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=badges. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


## Job change #102 step 1 SHARDFALL_TEST=badges: the STATUS card badges follow the control mode and the idle count;
## the old top-left chip is hidden by default (it is an old place now).
func tick(_delta: float) -> void:
	var h = G.hud
	h.old_places = false
	h.set_chip("DIRECT: Alpha")
	h.set_idle_count(2)
	h._refresh_badges()
	var ok: bool = h.badge_mode.text == "DIRECT" and h.badge_mode.modulate.is_equal_approx(Color(1.0, 0.75, 0.3))
	ok = ok and h.badge_idle.text == "Idle 2"
	ok = ok and not h.chip.visible
	h.set_chip("STRATEGIC")
	h.set_idle_count(0)
	h._refresh_badges()
	ok = ok and h.badge_mode.text == "STRATEGIC" and h.badge_idle.text == "Idle 0"
	# Job change #102 step 8: truce/war badge follows the truce state (War when none runs).
	ok = ok and h.badge_truce.text == "War"
	G.Truce.active = true
	G.Truce.end_at = G.time + 42.0
	h._refresh_badges()
	ok = ok and h.badge_truce.text.begins_with("Truce") and h.badge_truce.text.contains("s")
	G.Truce.active = false
	h._refresh_badges()
	ok = ok and h.badge_truce.text == "War"
	print("badges: truce badge %s" % h.badge_truce.text)
	print("badges: mode %s idle %s chip_visible %s" % [h.badge_mode.text, h.badge_idle.text, str(h.chip.visible)])
	print("badges: PASS" if ok else "badges: FAIL")
	main.get_tree().quit()
