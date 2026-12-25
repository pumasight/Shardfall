# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=onpost (Tim 2026-12-25): officers guarding the base or holding high ground run themselves (no
# Y/N questions), warn once when about to be overrun, and go back to their post after a push the player ordered.
# Ctrl+A selects the whole army.
extends "res://scripts/tests/test_base.gd"


func tick(_delta: float) -> void:
	G.squads[G.PLAYER] = []
	var st = G.staff[G.PLAYER]
	var was_truce: bool = G.Truce.active
	G.Truce.active = false
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var men: Array = []
	for i in 4:
		men.append(main.spawn_unit("trooper", G.PLAYER, hq.position + Vector3(9.0 + i, 0.0, 9.0)))
	var sq = men[0].squad
	var free_before: bool = not sq.on_post()
	sq.defend(hq)
	var posted: bool = sq.on_post()
	# A question for this squad is never asked: doctrine answers.
	st.pending = {}
	st.ask_reinforce(sq, hq.position, 9)
	var quiet: bool = st.pending.is_empty()
	# A push ordered by the player, then calm: back to guarding, and handed back to its officer.
	G.issue(G.PLAYER, {"type": "amove", "units": men, "pos": hq.position + Vector3(40.0, 0.0, 40.0)})
	var remembered: bool = not sq.post.is_empty() and not sq.on_post()
	for m in men:
		m.order = "amove"
	_think(st, 1)
	for m in men:
		m.order = "idle"
		m.target = null
	_think(st, 12)
	var returned: bool = sq.defend_b == hq and sq.post.is_empty() and not sq.yours and sq.on_post()
	# A new Hold from the player replaces the old post.
	G.issue(G.PLAYER, {"type": "amove", "units": men, "pos": hq.position + Vector3(40.0, 0.0, 40.0)})
	sq.hold(hq.position + Vector3(60.0, 0.0, 60.0))
	var replaced: bool = sq.post.is_empty()
	# Overrun warning: once, when half the squad is gone and the enemy is there.
	sq.defend(hq)
	sq._peak = 4
	men[2].alive = false
	men[3].alive = false
	var foe = main.spawn_unit("trooper", G.ENEMY, men[0].position + Vector3(8.0, 0.0, 0.0))
	G.rebuild_hash()
	foe.visible = true
	_think(st, 1)
	var warned: bool = sq.post_warned
	foe.alive = false
	G.rebuild_hash()
	# Select all takes every fighter.
	var ev := InputEventKey.new()
	ev.keycode = KEY_A
	ev.ctrl_pressed = true
	ev.pressed = true
	main._unhandled_input(ev)
	var all: bool = main.selected.has(men[0]) and main.selected.has(men[1]) and main.mode == ""
	G.Truce.active = was_truce
	var ok: bool = free_before and posted and quiet and remembered and returned and replaced and warned and all
	print("onpost: free %s posted %s quiet %s remembered %s returned %s replaced %s warned %s selectall %s" % [
		free_before, posted, quiet, remembered, returned, replaced, warned, all])
	print("onpost: PASS" if ok else "onpost: FAIL")
	main.end_test()


func _think(st, secs: int) -> void:
	for i in secs:
		st.lead._t = 10.0
		st.lead.think(0.0, st)
