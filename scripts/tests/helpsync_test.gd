# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=helpsync. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=helpsync: the F1 sheet (helppanel.gd) lists every keymap row, names no unknown action,
## keeps every line short enough for its column, and shows a rebound key with its new name.
func tick(_delta: float) -> void:
	if not main._scn.is_empty():
		return
	main._scn = {"done": true}
	var HP := preload("res://scripts/helppanel.gd")
	var KM := preload("res://scripts/keymap.gd")
	var ok := {}
	var covered: Array = HP.covered_ids()
	var missing := []
	for r in KM.ROWS:
		if not covered.has(r[0]):
			missing.append(r[0])
	ok["every_row_listed"] = missing.is_empty()
	var unknown := []
	for id in covered:
		if KM._row(id).is_empty():
			unknown.append(id)
	ok["no_unknown_ids"] = unknown.is_empty()
	var long_lines := []
	for sec in HP.entries():
		for r in sec["resolved"]:
			if r[1].length() > HP.DESC_MAX or r[0].length() > HP.KEY_MAX:
				long_lines.append(r[1])
	ok["no_clipped_lines"] = long_lines.is_empty()
	var panel: ScrollContainer = HP.build(null, 300.0)
	ok["builds"] = panel != null and panel.get_child_count() == 1
	# A rebound key must show in the sheet. Use a scratch keybinds file so the player's file is untouched.
	var old_path: String = KM.path
	var old_over: Dictionary = KM.overrides.duplicate()
	KM.path = "user://helpsync_test_keys.cfg"
	KM.set_binding("a", KEY_Q)
	var shows_rebind := false
	for sec in HP.entries():
		for r in sec["resolved"]:
			if r[2] == "a" and r[0] == "Q":
				shows_rebind = true
	KM.reset_bindings()
	KM.overrides = old_over
	KM.path = old_path
	ok["rebind_shown"] = shows_rebind
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("HELPSYNC %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	if not missing.is_empty():
		print("HELPSYNC missing: %s" % str(missing))
	if not unknown.is_empty():
		print("HELPSYNC unknown: %s" % str(unknown))
	if not long_lines.is_empty():
		print("HELPSYNC long: %s" % str(long_lines))
	main._quit_now()
