# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=boxarmy: a box selection over fighters, harvesters and scouts takes the fighters; harvesters alone still pick.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	var h = main.spawn_unit("harvester", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	var t = main.spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 20.0))
	var s = main.spawn_unit("scout", G.PLAYER, Vector3(24.0, 0.0, 20.0))
	var mixed: Array = main.box_picks([h, s, t])
	var alone: Array = main.box_picks([h])
	var ok: bool = mixed == [t] and alone == [h]
	print("boxarmy: fighters only %s, harvester alone %s" % [mixed == [t], alone == [h]])
	print("boxarmy: PASS" if ok else "boxarmy: FAIL")
	main.end_test()
