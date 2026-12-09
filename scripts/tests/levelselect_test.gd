# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=levelselect. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const LevelsScript = preload("res://scripts/levels.gd")

## SHARDFALL_TEST=levelselect: the level select panel lists Sandbox plus every level, M toggles it,
## and nothing is picked yet (LevelsScript.chosen = 0). Picking itself reloads the scene, so it is not run here.
func tick(_delta: float) -> void:
	var problems: Array = []
	var panel = main.hud.level_panel
	if panel == null:
		problems.append("no level panel")
	else:
		var buttons := 0   # only level entries; the panel also has settings buttons (difficulty, UI size...)
		for c in panel.get_children():
			buttons += main._count_buttons(c, true)
		if buttons != LevelsScript.ids().size() + 1:
			problems.append("buttons %d" % buttons)
		var before: bool = panel.visible
		main.hud.toggle_level_panel()
		if panel.visible == before:
			problems.append("toggle did nothing")
		main.hud.toggle_level_panel()
	if LevelsScript.chosen != 0:
		problems.append("chosen starts at %d" % LevelsScript.chosen)
	var ok := problems.is_empty()
	print("LEVELSELECT %s problems=%s" % ["PASS" if ok else "FAIL", str(problems)])
	main.get_tree().quit()
