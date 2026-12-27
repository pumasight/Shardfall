# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=officerkeys: 1-9 and 0 pick officers 1-10 (docs/design/UNIFIED-RULES.md step 3), a double tap goes to
# him, his number is on his card and in the strip, and hand-made groups work only when the switch is turned off.
extends "res://scripts/tests/test_base.gd"


func _press(k: int, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = k
	ev.ctrl_pressed = ctrl
	main._key(ev)


func _is(sq) -> bool:
	return main.selected.size() == sq.living().size() and main.selected.all(func(u): return u.squad == sq)


func tick(_delta: float) -> void:
	G.Features._snap["states"]["officer_keys"] = "on"
	for u in G.units_of(G.PLAYER):
		if u.weapon != "":
			u.alive = false
	G.squads[G.PLAYER] = []
	var hq: Vector3 = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO).position
	for n in 10:
		var sq = G._new_squad(G.PLAYER)
		for i in 2:
			var u = main.spawn_unit("trooper", G.PLAYER, hq + Vector3(-10.0 + n * 2.0, 0.0, 12.0 + i * 2.0))
			if u.squad != null:
				u.squad.remove(u)
			sq.add(u)
	var all: Array = G.squads[G.PLAYER]
	var res := {}
	_press(KEY_3)
	res["third"] = _is(all[2])
	_press(KEY_0)
	res["tenth"] = _is(all[9])
	main.cam.position = Vector3.ZERO
	_press(KEY_4)
	var stayed: bool = main.cam.position == Vector3.ZERO
	_press(KEY_4)
	res["double"] = stayed and main.cam.position != Vector3.ZERO
	var panel = main.hud.commander_panel
	panel._t = 0.0
	panel.refresh(1.0)
	res["card"] = panel.open_sq == all[3] and panel._rows[all[3]]["name"].text.contains(" 4 ") and panel._tags[all[9]].text.begins_with("0 ")
	for m in all[4].living():
		m.alive = false
	_press(KEY_5)
	res["nobody"] = _is(all[3])   # an empty squad leaves the selection alone
	main.groups.clear()
	_press(KEY_2, true)
	res["no_groups"] = main.groups.is_empty()
	G.Features._snap["states"]["officer_keys"] = "off"
	_press(KEY_2, true)
	res["old_way"] = main.groups.has(2)
	G.Features._snap["states"]["officer_keys"] = "on"
	var ok: bool = res.values().all(func(v): return v)
	print("officerkeys: %s" % res)
	print("officerkeys: PASS" if ok else "officerkeys: FAIL")
	main.end_test()
