# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=hilllook. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const Hills = preload("res://scripts/hills.gd")

## Change #103: puts a tank (selected) and troopers on the first plateau, one trooper on its ramp and one on
## the flat below, and points the camera there. The shot is taken by SHARDFALL_SHOT; then the game quits.
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var p: Dictionary = G.hills[0]
		var top := G.cell_center(p["hill"])
		var dir := Hills.ramp_dir(p)
		var down := Vector3(dir.x, 0.0, dir.y) * G.CELL
		var tank = main.spawn_unit("tank", G.PLAYER, top)
		main.spawn_unit("trooper", G.PLAYER, top + Vector3(3.0, 0.0, 2.0))
		main.spawn_unit("trooper", G.PLAYER, G.cell_center(p["ramp"][0]))
		main.spawn_unit("rocket", G.PLAYER, top + down * 8.0)
		tank.hp -= 20.0   # shows its health bar
		tank.cmd_stop()
		main._add_sel(tank)
		main.cam.position = top
		main.cam.dist = 30.0
		main.cam._apply()
		main.hud.help_panel.visible = false
		main._scn = {"top": top}
		return
	if main.hud.obj_panel != null:
		main.hud.obj_panel.modulate.a = 0.0
	for e in G.units:   # keep the fog from hiding the shot
		e.visible = true
	if main.shot_taken and main.test_t > main.shot_at + 1.0:
		main.get_tree().quit()
