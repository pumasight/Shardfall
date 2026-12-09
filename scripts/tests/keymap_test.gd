# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=keymap. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #96 SHARDFALL_TEST=saveload: give every "systems" block a non-default state, save, reset the systems
## to their defaults, load, and compare each system's block with the saved one. One PASS/FAIL per system.
## Continuation (uninterrupted run vs save+load run) is NOT covered here yet; see JOURNAL.md.
func tick(_delta: float) -> void:
	var KM = preload("res://scripts/keymap.gd")
	var conf: Array = KM.conflicts()
	var txt: String = KM.text()
	var ok: bool = conf.is_empty() and txt.contains("CONTROLS") and txt.contains("Esc") and txt.contains("ORDERS")
	# Rebinding: Stop (x) moves to Q; Q acts as x, the old x does nothing, a clash is refused, reload keeps it.
	KM.path = "user://keybinds_test.cfg"
	KM.reset_bindings()
	var rb_ok: bool = KM.set_binding("x", KEY_Q) == "" and KM.translate(KEY_Q) == KEY_X and KM.translate(KEY_X) == 0
	rb_ok = rb_ok and KM.translate(KEY_Y) == KEY_Y and KM.set_binding("g", KEY_Y) != "" and KM.set_binding("esc", KEY_INSERT) != ""
	KM.overrides.clear()
	KM.load_overrides()
	rb_ok = rb_ok and KM.translate(KEY_Q) == KEY_X and KM.bound_key("x") == KEY_Q and KM.conflicts().is_empty()
	KM.reset_bindings()
	rb_ok = rb_ok and KM.translate(KEY_X) == KEY_X and KM.translate(KEY_Q) == KEY_Q
	ok = ok and rb_ok
	# Part 2c: the rebind cursor. Enter starts a rebind of the cursor row, the next key is the new key,
	# Esc cancels, Delete resets the row, Home resets all; Esc with nothing waiting asks the caller to close.
	KM.reset_bindings()
	KM.cursor = KM.rebindable().find("x")
	var ui_ok: bool = KM.cursor >= 0 and not KM.rebindable().has("esc") and not KM.rebindable().has("f1")
	ui_ok = ui_ok and KM.text().contains("> ") and not KM.panel_key(KEY_ESCAPE)
	KM.panel_key(KEY_ENTER)
	ui_ok = ui_ok and KM.waiting == "x" and KM.panel_key(KEY_Q) and KM.waiting == "" and KM.translate(KEY_Q) == KEY_X
	KM.panel_key(KEY_ENTER)
	KM.panel_key(KEY_ESCAPE)
	ui_ok = ui_ok and KM.waiting == "" and KM.bound_key("x") == KEY_Q
	KM.panel_key(KEY_DELETE)
	ui_ok = ui_ok and KM.bound_key("x") == KEY_X and KM.conflicts().is_empty()
	KM.panel_key(KEY_ENTER)
	KM.panel_key(KEY_Q)
	KM.panel_key(KEY_HOME)
	ui_ok = ui_ok and KM.bound_key("x") == KEY_X and KM.overrides.is_empty()
	KM.reset_bindings()
	ok = ok and ui_ok
	# Part 3: the overview lists the groups and the bound overview key, and no text-only row ("-" key).
	var ov: String = KM.overview_text()
	var ov_ok: bool = ov.begins_with("KEYS") and ov.contains("ORDERS") and ov.contains("PANELS AND MENU") and ov.contains("hold to show")
	ov_ok = ov_ok and not ov.contains("  -  ") and not ov.contains("\n-")
	ok = ok and ov_ok
	print("KEYMAP %s rows=%d conflicts=%s rebind=%s cursor=%s overview=%s" % ["PASS" if ok else "FAIL", KM.ROWS.size(), conf, rb_ok, ui_ok, ov_ok])
	main.get_tree().quit()
