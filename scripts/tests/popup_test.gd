# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=popup. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	if main._scn.is_empty():
		# A quiet corner, far from every other unit, so nothing else kills the dummy enemy.
		var c: Vector2i = G.cell_of(Vector3(110.0, 0.0, 150.0))
		for dx in range(0, 40, 3):
			if G.area_free(c + Vector2i(dx, 0), Vector2i(2, 2)):
				c += Vector2i(dx, 0)
				break
		var b = main.spawn_building("popup", G.PLAYER, c, true)
		var e = main.spawn_unit("trooper", G.ENEMY, b.position + Vector3(30.0, 0.0, 0.0))
		e.hold_ground = true
		main._scn = {"b": b, "e": e, "t0": G.time, "phase": 0, "hidden0": b.concealed() and G.find_enemy(G.ENEMY, b.position, 30.0, false) != b, "hp0": e.hp}
		print("POPUP start hidden=%s" % main._scn["hidden0"])
		return
	var b = main._scn["b"]
	var e = main._scn["e"]
	var ph: int = main._scn["phase"]
	var dt: float = G.time - main._scn["t0"]
	if ph == 0 and dt <= 3.0:
		if is_instance_valid(e):
			e.position = b.position + Vector3(30.0, 0.0, 0.0)   # pin it outside the range
		if b.up_t > 0.0:
			main._scn["far_up"] = true
	elif ph == 0:
		main._scn["far_stays_down"] = not main._scn.has("far_up")
		e.position = b.position + Vector3(9.0, 0.0, 0.0)
		main._scn["phase"] = 1
		main._scn["t1"] = G.time
	elif ph == 1 and G.time - main._scn["t1"] > 3.0:
		var hit: bool = (not is_instance_valid(e)) or (not e.alive) or e.hp < main._scn["hp0"]
		main._scn["rose"] = b.up_t >= 1.0 or hit
		main._scn["targetable"] = G.find_enemy(G.ENEMY, b.position, 30.0, false) == b or hit
		main._scn["hit"] = hit
		if is_instance_valid(e):
			e.free()
		G.units.erase(e)
		main._scn["phase"] = 2
		main._scn["t2"] = G.time
	elif ph == 2 and G.time - main._scn["t2"] > 8.0:
		var down: bool = b.up_t == 0.0 and b.concealed()
		var ok: bool = main._scn["hidden0"] and main._scn["far_stays_down"] and main._scn["rose"] and main._scn["hit"] and down
		print("POPUP %s hidden0=%s far_stays_down=%s rose=%s targetable_up=%s shot=%s retracted=%s" % ["PASS" if ok else "FAIL", main._scn["hidden0"], main._scn["far_stays_down"], main._scn["rose"], main._scn["targetable"], main._scn["hit"], down])
		main.get_tree().quit()
