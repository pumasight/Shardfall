# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=trooperlook. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const Models = preload("res://scripts/models.gd")

## Job change #12: spawns a player tank, trooper and rocket next to the HQ and points the camera at them.
## The shot is taken by SHARDFALL_SHOT (the look is picked with SHARDFALL_TROOPER_LOOK); then the game quits.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var P := G.PLAYER
		var bp: Vector3 = G.nearest_building(P, "hq", Vector3.ZERO).position
		main.spawn_unit("tank", P, bp + Vector3(7.0, 0.0, 5.0))
		var trooper_unit = main.spawn_unit("trooper", P, bp + Vector3(8.5, 0.0, 0.0))
		main.spawn_unit("rocket", P, bp + Vector3(10.0, 0.0, -2.0))
		main.cam.position = Vector3(bp.x + 8.0, 0.0, bp.z + 1.0)
		var ld := OS.get_environment("SHARDFALL_LOOK_DIST")   # close-up shots: SHARDFALL_LOOK_DIST=6
		main.cam.dist = float(ld) if ld != "" else 14.0
		if ld != "":   # close-up: centre the camera on the trooper itself
			main.cam.position = trooper_unit.position
		main.cam._apply()
		main.hud.help_panel.visible = false   # the F1 sheet covers the middle of the shot
		main._scn = {"look": Models.trooper_look()}
		print("TROOPERLOOK setup look=%s" % main._scn["look"])
		return
	# The objective box (top centre) covers the trooper in the look shot. hud.gd sets visible every
	# frame, so hide it with alpha (hud.gd does not touch modulate).
	if main.hud.obj_panel != null:
		main.hud.obj_panel.modulate.a = 0.0
	if main.shot_taken and main.test_t > main.shot_at + 1.0:   # the shot is saved over the next frames
		main.get_tree().quit()
