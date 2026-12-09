# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=ranged. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


func tick(_delta: float) -> void:
	if main._scn.is_empty():
		var base = G.nearest_building(G.PLAYER, "", Vector3(18.0, 0.0, 153.0))
		var bp: Vector3 = base.position if base != null else Vector3(18.0, 0.0, 153.0)
		var m = main.spawn_unit("mortar", G.PLAYER, bp + Vector3(12.0, 0.0, -6.0))
		var near = main.spawn_unit("trooper", G.ENEMY, m.position + Vector3(0.0, 0.0, 8.0))
		var near_in: bool = m.in_reach(near)
		near.free()
		G.units.erase(near)
		var far = main.spawn_unit("trooper", G.ENEMY, m.position + Vector3(38.0, 0.0, 0.0))
		var far_in: bool = m.in_reach(far)
		var s = main.spawn_unit("sensor", G.PLAYER, m.position + Vector3(20.0, 0.0, 6.0))
		s.set_deployed(true)
		main._scn = {"m": m, "far": far, "t0": G.time, "hp0": far.hp, "near_in": near_in, "far_in": far_in}
		print("RANGED start min_range_blocks=%s far_in_reach=%s" % [not near_in, far_in])
		return
	var far = main._scn["far"]
	var hit: bool = (not is_instance_valid(far)) or (not far.alive) or far.hp < main._scn["hp0"]
	if not hit and G.time - main._scn["t0"] < 90.0:
		return
	var ok: bool = hit and (not main._scn["near_in"]) and main._scn["far_in"]
	print("RANGED %s hit=%s near_blocked=%s far_in_reach=%s" % ["PASS" if ok else "FAIL", hit, not main._scn["near_in"], main._scn["far_in"]])
	main.get_tree().quit()
