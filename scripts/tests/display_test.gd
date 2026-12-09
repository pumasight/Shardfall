# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=display. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #122 step 2 SHARDFALL_TEST=art: both art looks build the units, and the "new" look really
## swaps the trooper and tank models (mesh counts differ). Headless; visual only, no sim state touched.
## SHARDFALL_TEST=display (change #140): brightness/contrast save, load and clamp; the Environment gets them;
## classic and new differ only by the look base. Uses a temp settings folder.
func tick(_delta: float) -> void:
	var problems: Array = []
	var old_dir: String = G.Features.dir
	G.Features.dir = "user://display_test/"
	DirAccess.make_dir_recursive_absolute(G.Features.dir)
	DirAccess.remove_absolute(G.Features.dir + "features.json")
	G.Features.invalidate()
	if G.Display.brightness() != 1.0 or G.Display.contrast() != 1.0:
		problems.append("defaults are not 100%")
	G.Display.set_brightness(0.7)
	if absf(G.Display.brightness() - 0.7) > 0.001:
		problems.append("brightness did not save/load")
	G.Display.set_brightness(5.0)
	if G.Display.brightness() != G.Display.MAX_B:
		problems.append("brightness not clamped high")
	G.Display.set_brightness(-1.0)
	if G.Display.brightness() != G.Display.MIN_B:
		problems.append("brightness not clamped low")
	G.Display.set_contrast(9.0)
	if G.Display.contrast() != G.Display.MAX_C:
		problems.append("contrast not clamped")
	G.Display.reset()
	if G.Display.brightness() != 1.0 or G.Display.contrast() != 1.0:
		problems.append("reset failed")
	var env := Environment.new()
	G.Display.apply(env, "new")
	if not env.adjustment_enabled or absf(env.adjustment_brightness - G.Display.NEW_LOOK_BASE_B) > 0.001:
		problems.append("new look base not applied")
	G.Display.apply(env, "classic")
	if absf(env.adjustment_brightness - 1.0) > 0.001:
		problems.append("classic should be neutral at 100%")
	G.Display.step_brightness(-1)
	if absf(G.Display.brightness() - 0.95) > 0.001:
		problems.append("step failed")
	DirAccess.remove_absolute(G.Features.dir + "features.json")
	G.Features.invalidate()
	G.Features.dir = old_dir
	print("DISPLAY %s %s" % ["PASS" if problems.is_empty() else "FAIL", str(problems)])
	main.get_tree().quit()
