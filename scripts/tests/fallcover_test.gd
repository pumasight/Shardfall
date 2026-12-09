# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=fallcover. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #78 slice 3 SHARDFALL_TEST=fallcover: an outnumbered Balanced squad with a friendly building between
## it and the foes falls back to the spot behind that building, not the plain 10 m step.
func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var p := Vector3(56.0, 0.0, 60.0)
	for i in 3:
		G.join_squad(main.spawn_unit("trooper", G.PLAYER, p + Vector3(i * 1.5, 0.0, 0.0)))
	var sq = G.squads[G.PLAYER][0]
	var b = main.spawn_building("power", G.PLAYER, G.cell_of(Vector3(62.0, 0.0, 60.0)), true)
	for i in 6:
		main.spawn_unit("trooper", G.ENEMY, Vector3(70.0, 0.0, 57.0 + i * 1.0))
	G.rebuild_hash()
	sq.members = sq.living()
	sq.authority = 1
	sq._check_outnumbered(1.0)
	var on_cover: bool = sq._support_quiet.has("pullback") and sq.hold_pos.x < b.position.x and sq.hold_pos.x > b.position.x - 6.0
	var plain_step_x: float = sq._centre().x - 10.0
	var not_plain: bool = absf(sq.hold_pos.x - plain_step_x) > 3.0
	var ok: bool = on_cover and not_plain
	print("COVER %s hold=%s building=%s plain_step_x=%.1f" % ["PASS" if ok else "FAIL", sq.hold_pos, b.position, plain_step_x])
	main.get_tree().quit()
