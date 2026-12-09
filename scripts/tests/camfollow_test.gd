# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=camfollow. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=camfollow: F3 follow glides to the selection, stops on a key pan, and the objective box sits below
## the top bar (it used to cover the credits and power bar).
func tick(_delta: float) -> void:
	if main._scn.is_empty():
		main._scn = {"n": 0}
	main._scn["n"] += 1
	if main._scn["n"] < 6:
		return
	var ok := {}
	main.selected = []
	ok["no_target_when_empty"] = main._follow_target() == null
	var u = null
	for e in G.units:
		if e.team == G.PLAYER and e.alive:
			u = e
			break
	ok["have_unit"] = u != null
	if u != null:
		main.selected = [u]
		var t: Variant = main._follow_target()
		ok["target_is_unit"] = t is Vector3 and (t as Vector3).distance_to(u.position) < 0.01
		main.cam.position = u.position + Vector3(30.0, 0.0, 30.0)
		main.cam.follow_on = true
		for i in 60:
			main.cam._process(1.0 / 60.0)
		var d := Vector2(main.cam.position.x - u.position.x, main.cam.position.z - u.position.z).length()
		ok["glides_to_unit"] = d < 3.0
		ok["still_following"] = main.cam.follow_on
		main.cam.follow_on = false
		main.cam.position = u.position + Vector3(30.0, 0.0, 30.0)
		main.cam._process(1.0 / 60.0)
		ok["off_does_not_move"] = Vector2(main.cam.position.x - u.position.x, main.cam.position.z - u.position.z).length() > 30.0
	main.hud._update_objective(0.0)
	ok["obj_box_exists"] = main.hud.obj_panel != null
	ok["obj_card_in_column"] = main.hud.obj_panel.get_parent() == main.hud.card_bodies["STATUS"].get_parent().get_parent().get_parent()
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("CAMFOLLOW %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()
