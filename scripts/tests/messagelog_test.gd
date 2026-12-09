# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=messagelog. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #100 step 1 SHARDFALL_TEST=messagelog: message() and alert() each add one line to the side-panel
## log, newest on top, colour kept; the old on-map pop-up is hidden by default; the log is capped.
func tick(_delta: float) -> void:
	var h = G.hud
	for c in h.log_box.get_children():
		h.log_box.remove_child(c)
		c.free()
	h.old_places = false
	h.message("LOG-TEST-ONE", Color(1, 0, 0))
	h.alert("LOG-TEST-TWO", Color(0, 1, 0), Vector3.INF)
	var kids: Array = h.log_box.get_children()
	var ok := kids.size() == 2
	if ok:
		ok = kids[0].text.ends_with("LOG-TEST-TWO") and kids[1].text.ends_with("LOG-TEST-ONE")   # newest on top
		ok = ok and kids[0].get_theme_color("font_color").is_equal_approx(Color(0, 1, 0))
		ok = ok and kids[1].get_theme_color("font_color").is_equal_approx(Color(1, 0, 0))
	var pop_hidden: bool = not h.msgs.get_child(h.msgs.get_child_count() - 1).visible
	ok = ok and pop_hidden
	# Job change #100 step 2: a campaign hint goes into the log and its on-map pop-up stays hidden by default
	h.show_hint("HINT-TEST")
	var hint_ok: bool = h.log_box.get_child(0).text.ends_with("Hint: HINT-TEST") and (h.hint_panel == null or not h.hint_panel.visible)
	ok = ok and hint_ok
	# Job change #100 step 3: the idle count is a log line and its on-map label stays hidden by default
	h.set_idle_count(0)
	h.set_idle_count(3)
	var idle_ok: bool = h.log_box.get_child(0).text.contains("3 idle units") and (h.idle_lbl == null or not h.idle_lbl.visible)
	ok = ok and idle_ok
	for i in range(h.MESSAGE_LOG_MAX + 5):
		h.log_line("FILL %d" % i)
	ok = ok and h.log_box.get_child_count() == h.MESSAGE_LOG_MAX
	print("messagelog: lines %d pop_hidden %s hint_logged %s idle_logged %s" % [h.log_box.get_child_count(), str(pop_hidden), str(hint_ok), str(idle_ok)])
	print("messagelog: PASS" if ok else "messagelog: FAIL")
	main.get_tree().quit()
