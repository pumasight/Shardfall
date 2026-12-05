# Shardfall - GPL-3.0-or-later
# Guard (#145): a windowed test, screenshot or dev-tool run must never open a window on the user's own screen.
# tools/offscreen.sh sets SHARDFALL_OFFSCREEN=1 and runs under Xvfb. Without that (or SHARDFALL_ALLOW_MAIN_DISPLAY=1)
# a test/tool window quits at once. Headless runs and normal play are not affected.
extends RefCounted


## True when this run is a test/shot/tool (not normal play).
static func is_test_run() -> bool:
	return OS.get_environment("SHARDFALL_TEST") != "" or OS.get_environment("SHARDFALL_SHOT") != ""


## Call first thing in every windowed test/tool entry point. Returns true if the run was refused (already quitting).
static func refuse_on_main_display(tree: SceneTree, force_test := false) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not (force_test or is_test_run()):
		return false
	if OS.get_environment("SHARDFALL_OFFSCREEN") == "1" or OS.get_environment("SHARDFALL_ALLOW_MAIN_DISPLAY") == "1":
		return false
	print("REFUSED: windowed test/tool on the main display. Use tools/offscreen.sh <command>, or SHARDFALL_ALLOW_MAIN_DISPLAY=1.")
	tree.set_pause(true)
	tree.quit(3)
	return true
