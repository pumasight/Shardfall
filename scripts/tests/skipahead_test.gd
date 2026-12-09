# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=skipahead. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const ReplayRec = preload("res://scripts/replay.gd")      # Job change #95: replays

## SHARDFALL_TEST=pause: pause, order a tank to move, check it does not move for 3 s, resume, check it moves.
## SHARDFALL_TEST=gamespeed: a tank drives 2 s at 0.5x, 1x, 2x, 4x; distance must scale with the speed; the
## selector steps through the four speeds and clamps at both ends.
func tick(_delta: float) -> void:
	var ok := {}
	var MM = preload("res://scripts/mission_memory.gd")
	# (b) skip: 4x, back to the old speed on an alert, a hit, an order or a sighting; never restores 4x
	main._set_speed(2.0)
	main._toggle_skip()
	ok["fast"] = main.skip.on and G.sim_speed == 4.0
	G.hud.alert("Dusk: ground sight is shorter for a while.")   # routine news must NOT stop the skip
	G.hud.alert("1 idle unit waiting for orders. Press . to find them.")
	main._skip_check(0.1)
	ok["routine_alert_keeps"] = main.skip.on and G.sim_speed == 4.0
	G.hud.alert("Enemy attack wave 1 incoming from the north!")
	main._skip_check(0.1)
	ok["alert_stops"] = not main.skip.on and G.sim_speed == 2.0
	main._toggle_skip()
	G.HitArc.player_hits += 1
	main._skip_check(0.1)
	ok["hit_stops"] = not main.skip.on and G.sim_speed == 2.0
	main._toggle_skip()
	G.player_orders += 1
	main._skip_check(0.1)
	ok["order_stops"] = not main.skip.on
	main._toggle_skip()
	main._toggle_skip()
	ok["toggle_off"] = not main.skip.on and G.sim_speed == 2.0
	main._set_speed(4.0)
	main._toggle_skip()
	main._toggle_skip()
	ok["no_restore_4x"] = G.sim_speed == 1.0
	var s2 = main.skip.get_script().new()
	s2.start(1.0, 0, 0, 0)
	ok["quiet"] = s2.stop_reason(0, 0, 0, false) == "" and s2.stop_reason(0, 0, 0, true) != ""
	# a real player order through the command layer counts, a squad (staff) order does not
	var t = main.spawn_unit("tank", G.PLAYER, Vector3(18.0, 0.0, 153.0))
	var n0: int = G.player_orders
	G.issue(G.PLAYER, {"type": "move", "units": [t], "pos": Vector3(30.0, 0.0, 153.0)})
	var n1: int = G.player_orders
	G.issue(G.PLAYER, {"type": "move", "units": [t], "pos": Vector3(40.0, 0.0, 153.0), "from_squad": true})
	ok["orders_counted"] = n1 == n0 + 1 and G.player_orders == n1
	# (a) restart: the seed is handed over once; a dialog asks only when progress is unsaved
	ReplayRec.restart_seed = "4242"
	ok["seed_once"] = ReplayRec.pending_seed() == "4242" and ReplayRec.pending_seed() == ReplayRec.pending_file
	G.game_over = false
	G.time = 5.0
	main._last_save_t = -1.0
	main._restart_skirmish()
	ok["restart_asks"] = main._restart_dialog != null and main._restart_dialog.visible
	main._restart_dialog.hide()
	# (c) per-mission memory: round trip, missions kept apart, off by default
	MM.path = "user://test_mission_settings.cfg"
	DirAccess.remove_absolute(MM.path)
	MM.put_for(3, 2.0, "Classic")
	MM.put_for(5, 0.5, "My layout")
	var m3: Dictionary = MM.get_for(3)
	ok["memory"] = m3.get("speed") == 2.0 and m3.get("layout") == "Classic" and MM.get_for(5).get("speed") == 0.5 and MM.get_for(9).is_empty()
	ok["memory_default_off"] = not G.Features.on("mission_memory")
	DirAccess.remove_absolute(MM.path)
	# #168 slow down for fights: option on, 4x, a hit -> 1x; off -> unchanged; slow motion untouched; no re-trigger
	ok["fight_default_on"] = G.Features.on("slow_for_fights")
	G.Features.snapshot()
	var was_st = G.Features._snap.get("states", {}).get("slow_for_fights", "auto")
	G.Features._snap["states"]["slow_for_fights"] = "off"
	main._set_speed(4.0)
	main._fight_check(0.1)
	G.HitArc.player_hits += 1
	main._fight_check(0.1)
	ok["fight_off_keeps"] = G.sim_speed == 4.0
	G.Features._snap["states"]["slow_for_fights"] = "on"
	main.fight.on = false
	main._fight_check(0.1)   # arms
	ok["fight_armed"] = main.fight.on and G.sim_speed == 4.0
	G.HitArc.player_hits += 1
	main._fight_check(0.1)
	ok["fight_hit_slows"] = G.sim_speed == 1.0 and not main.fight.on
	main._fight_check(0.1)
	G.HitArc.player_hits += 1
	main._fight_check(0.1)
	ok["fight_no_retrigger"] = G.sim_speed == 1.0
	main._set_speed(2.0)
	main._fight_check(0.1)   # re-arm at the new speed
	G.hud.alert("Dusk: ground sight is shorter for a while.")
	main._fight_check(0.1)
	ok["fight_routine_keeps"] = G.sim_speed == 2.0
	G.hud.alert("Our base is under attack!")
	main._fight_check(0.1)
	ok["fight_alert_slows"] = G.sim_speed == 1.0
	main._set_speed(0.25)
	G.HitArc.player_hits += 1
	main._fight_check(0.1)
	G.HitArc.player_hits += 1
	main._fight_check(0.1)
	ok["fight_slowmo_kept"] = G.sim_speed == 0.25
	G.Features._snap["states"]["slow_for_fights"] = was_st
	main._set_speed(1.0)
	var all_ok := true
	for k in ok:
		all_ok = all_ok and ok[k]
	print("SKIPAHEAD %s %s" % ["PASS" if all_ok else "FAIL", str(ok)])
	main._quit_now()
