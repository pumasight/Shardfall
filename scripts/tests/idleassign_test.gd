# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=idleassign. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func _init() -> void:
	falls_through = true


## SHARDFALL_TEST=idleassign (job change #74): an idle trooper gets a reminder at 45 s and is sent to defend the
## base at 105 s; a held trooper, a trooper with a queued waypoint and a bomber are never assigned; a player order
## takes a unit back from auto-assign; Backspace gives the batch back and it is not re-assigned for 2 minutes.
func tick(_delta: float) -> void:
	G.Features._snap["states"]["officers_lead"] = "off"   # this check needs squads that wait for orders
	# Hill garrison (#174) would take free men up a hill; this test is about the idle reminder.
	G.Features._snap["states"]["hill_garrison"] = "off"
	for u in G.units:
		if u.team == G.PLAYER:
			u.cmd_stop()
		if u.squad != null:
			u.squad.remove(u)   # #181: the new trooper would join the start tanks' company, whose officer then sends it off
	G.squads[G.PLAYER] = []
	main.groups.clear()
	main.idle_watch.start_after = 0.0
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	var base: Vector3 = hq.position if hq != null else Vector3(18.0, 0.0, 153.0)
	var t_a = main.spawn_unit("trooper", G.PLAYER, base + Vector3(6.0, 0.0, 6.0))
	var t_hold = main.spawn_unit("trooper", G.PLAYER, base + Vector3(8.0, 0.0, 6.0))
	t_hold.hold_ground = true
	var t_wp = main.spawn_unit("trooper", G.PLAYER, base + Vector3(10.0, 0.0, 6.0))
	t_wp.cmd_move(base + Vector3(60.0, 0.0, 6.0))
	t_wp.cmd_move(base + Vector3(60.0, 0.0, -20.0), true)
	var bomber = main.spawn_unit("bomber", G.PLAYER, base + Vector3(12.0, 0.0, 6.0))
	var h = main.spawn_unit("harvester", G.PLAYER, base + Vector3(14.0, 0.0, 6.0))
	for i in 450:   # 45 s: reminder only
		G.tick(0.1)
		main.idle_watch.tick(0.1, main.groups)
	var reminded_ok: bool = main.idle_watch.reminders >= 1 and not main.idle_watch.assigned.has(t_a)
	for i in 700:   # 115 s: t_a assigned (reminder at ~45 s + 60 s; a little slack for float steps)
		G.tick(0.1)
		main.idle_watch.tick(0.1, main.groups)
	var a_ok: bool = main.idle_watch.assigned.has(t_a) and t_a.order != "idle"
	var hold_ok: bool = not main.idle_watch.assigned.has(t_hold) and t_hold.order == "idle"
	var wp_ok: bool = not main.idle_watch.assigned.has(t_wp)
	var bomber_ok: bool = not main.idle_watch.assigned.has(bomber) and bomber.order == "idle"
	var harvest_ok: bool = h.order == "harvest" or main.idle_watch.assigned.has(h)
	var group_ok: bool = main.groups.values().any(func(a): return a.has(t_a))
	G.issue(G.PLAYER, {"type": "move", "units": [t_a], "pos": base + Vector3(-20.0, 0.0, 0.0)})
	G.tick(0.1)
	main.idle_watch.tick(0.1, main.groups)
	var override_ok: bool = not main.idle_watch.assigned.has(t_a)
	var t_b = main.spawn_unit("trooper", G.PLAYER, base + Vector3(4.0, 0.0, -6.0))
	for i in 1650:   # t_b: idle 45 s (reminder), assigned 60 s later
		G.tick(0.1)
		main.idle_watch.tick(0.1, main.groups)
	var b_ok: bool = main.idle_watch.assigned.has(t_b)
	var msg: String = main.idle_watch.undo(main.groups)
	var undo_ok: bool = not main.idle_watch.assigned.has(t_b) and t_b.order == "idle" and msg.begins_with("Auto-assign undone")
	for i in 300:   # 30 s later: still no auto-assign (2 minute block)
		G.tick(0.1)
		main.idle_watch.tick(0.1, main.groups)
	var block_ok: bool = not main.idle_watch.assigned.has(t_b) and t_b.order == "idle"
	var ok: bool = reminded_ok and a_ok and hold_ok and wp_ok and bomber_ok and harvest_ok and group_ok and override_ok and b_ok and undo_ok and block_ok
	print("IDLE74 %s reminded=%s assigned=%s hold=%s waypoint=%s bomber=%s harvest=%s group=%s override=%s t_b=%s undo=%s blocked=%s" % ["PASS" if ok else "FAIL", reminded_ok, a_ok, hold_ok, wp_ok, bomber_ok, harvest_ok, group_ok, override_ok, b_ok, undo_ok, block_ok])
	main.end_test()
