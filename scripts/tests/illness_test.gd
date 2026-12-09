# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=illness. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

func tick(_delta: float) -> void:
	var I = G.Illness
	var ok := {}
	var made: Array = []
	for side in 2:
		for i in 8:
			made.append(main.spawn_unit("trooper", side, Vector3(float(i) * 2.0, 0.0, 30.0 * side)))
	var hp0 := []
	for u in made:
		hp0.append(u.hp)
	G.Events.force_k = 1.0
	# 1) Seeded run: outbreaks happen, same seed gives the same history, HP is untouched.
	I.reset(5)
	G.time = 0.0
	for i in 3000:
		G.time += 1.0
		I.tick(1.0)
	var hist_a: Array = I.history.duplicate()
	ok["outbreaks_happen"] = hist_a.size() > 0
	var hp_ok := true
	for k in made.size():
		if made[k].hp != hp0[k]:
			hp_ok = false
	ok["no_deaths_or_damage"] = hp_ok
	for u in made:
		u.sick_until = -1.0
	I.reset(5)
	G.time = 0.0
	for i in 3000:
		G.time += 1.0
		I.tick(1.0)
	ok["same_seed_same_outbreak"] = hist_a.size() > 0 and I.history == hist_a
	# 2) Outbreak effects: capped, slower, weaker, recovers.
	for u in made:
		u.sick_until = -1.0
	I.reset(9)
	G.time = 400.0
	var n: int = I.outbreak(0)
	ok["capped"] = n >= 1 and n <= I.MAX_SICK
	var sick: Array = []
	var healthy: Array = []
	for u in made:
		if u.team != 0:
			continue
		if u.sick_until > 0.0:
			sick.append(u)
		else:
			healthy.append(u)
	ok["count_matches"] = sick.size() == n and healthy.size() > 0
	if not sick.is_empty() and not healthy.is_empty():
		var s = sick[0]
		# Slice 2: the green "+" shows on sick troopers only.
		s._update_sick_mark()
		healthy[0]._update_sick_mark()
		ok["mark_on_sick"] = s.sick_mark_visible()
		ok["no_mark_healthy"] = not healthy[0].sick_mark_visible()
		ok["slower_weaker"] = absf(I.speed_mult(s) - I.SPEED_MULT) < 0.001 and absf(I.dmg_mult(s) - I.DMG_MULT) < 0.001
		ok["healthy_normal"] = I.speed_mult(healthy[0]) == 1.0 and I.dmg_mult(healthy[0]) == 1.0
		var until: float = s.sick_until
		G.time = until - 1.0
		I.tick(1.0)
		ok["still_sick_before_end"] = s.sick_until > 0.0
		G.time = until + 1.0
		I.tick(1.0)
		ok["recovers"] = s.sick_until < 0.0 and I.speed_mult(s) == 1.0
		s._update_sick_mark()
		ok["mark_cleared"] = not s.sick_mark_visible()
		ok["duration_1_to_1.5_min"] = until - 400.0 >= I.SICK_MIN and until - 400.0 <= I.SICK_MAX + 0.01
	# 2b) Slice 3 spread: sick troopers pass it on, capped at MAX_SICK per outbreak, same seed same result.
	for u in made:
		u.sick_until = -1.0
	var spread_runs: Array = []
	for rep in 2:
		for u in made:
			u.sick_until = -1.0
		I.reset(9)
		G.time = 400.0
		I.outbreak(0)
		for i in 120:
			G.time += 1.0
			I.tick(1.0)
		spread_runs.append(I.spread_count[0])
	ok["spread_happens"] = spread_runs[0] > 0
	ok["spread_capped"] = spread_runs[0] <= I.MAX_SICK
	ok["spread_same_seed"] = spread_runs[0] == spread_runs[1]
	for u in made:
		u.sick_until = -1.0
	I.reset(9)
	# 2c) Slice 4 rest: a sick trooper beside its own building recovers twice as fast; one far away does not.
	var rest_ok := false
	var rest_far := false
	var blds := G.buildings.filter(func(b): return is_instance_valid(b) and b.team == 0 and b.hp > 0.0)
	if not blds.is_empty() and not made.is_empty():
		var ru = made[0]
		ru.position = blds[0].position + Vector3(2.0, 0.0, 2.0)
		ru.sick_until = G.time + 60.0
		rest_ok = I.resting(ru)
		var before: float = ru.sick_until
		I._recover()
		rest_ok = rest_ok and absf((before - 1.0) - ru.sick_until) < 0.001
		ru.position = Vector3(-500.0, 0.0, -500.0)
		rest_far = not I.resting(ru)
		ru.sick_until = -1.0
	ok["rest_faster_at_base"] = rest_ok
	ok["no_rest_far_away"] = rest_far
	# 2d) Slice 5 squad withdrawal: two sick members make a Cautious squad fall back to a building; a Bold one pushes on.
	G.squads[G.PLAYER] = []
	G.time = 500.0
	var sq_home: Vector3 = blds[0].position + Vector3(20.0, 0.0, 20.0) if not blds.is_empty() else Vector3(60.0, 0.0, 60.0)
	var sq_units: Array = []
	for i in 3:
		sq_units.append(main.spawn_unit("trooper", G.PLAYER, sq_home + Vector3(float(i) * 2.0, 0.0, 0.0)))
	for u in sq_units:
		G.join_squad(u)
	var squad = G.squads[G.PLAYER][0]
	squad.members = squad.living()
	for i in 2:
		sq_units[i].sick_until = G.time + 60.0
	squad.authority = 0
	squad._sick_quiet = -INF
	squad._sick_t = 1.0
	squad.last_decision = ""
	squad._check_sick(1.0)
	ok["squad_withdraws_fever"] = squad.last_decision == "withdrew: fever"
	squad.authority = 2
	squad._sick_quiet = -INF
	squad._sick_t = 1.0
	squad.last_decision = ""
	squad._check_sick(1.0)
	ok["squad_bold_pushes_on"] = squad.last_decision == ""
	# 2e) Slice 7: the AI's wave filter keeps sick troopers at home; healthy idle ones still go.
	var AiScript = preload("res://scripts/ai.gd")
	ok["ai_wave_skips_sick"] = not AiScript.wave_fit("idle", G.time + 60.0, 5.0) and AiScript.wave_fit("idle", -1.0, 5.0)
	for u in sq_units:
		u.sick_until = -1.0
		G.units.erase(u)
		u.queue_free()
	G.squads[G.PLAYER] = []
	for u in made:
		u.sick_until = -1.0
	I.reset(9)
	# 3) Switch off: no outbreaks at all.
	G.Events.force_k = 1.0
	G.Features.FORCED_OFF = PackedStringArray(["illness"])
	I.reset(5)
	G.time = 0.0
	for i in 3000:
		G.time += 1.0
		I.tick(1.0)
	ok["switch_off_no_outbreak"] = I.history.is_empty()
	G.Features.FORCED_OFF = PackedStringArray()
	# Cleanup: restore the old defaults for the rest of the game.
	G.Events.force_k = -1.0
	for u in made:
		G.units.erase(u)
		u.queue_free()
	I.reset()
	G.time = 0.0
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	print("ILLNESS %s %s spread=%s" % ["PASS" if good else "FAIL", ok, spread_runs])
	main.get_tree().quit()
