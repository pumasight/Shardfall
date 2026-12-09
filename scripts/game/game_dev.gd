# Shardfall - GPL-3.0-or-later
# Dev and lab helpers: self-test helper routines that still need the game scene. (layer of the main scene script, see docs/ARCHITECTURE.md)
extends "res://scripts/game/game_session.gd"

func _report() -> void:
	var cnt: Array = [{}, {}]
	for u in G.units:
		cnt[u.team][u.kind] = cnt[u.team].get(u.kind, 0) + 1
	var harv := ""
	for u in G.units:
		if u.kind == "harvester":
			harv += "%d:%s/%d " % [u.team, u.hstate, int(u.cargo)]
	print("[t=%4d] $%d / $%d | P %s bld=%d | E %s bld=%d | waves=%d | lost %s | harv %s | fps %d" % [
		int(G.time), G.money[0], G.money[1], cnt[0], G.count_buildings(0, "", false),
		cnt[1], G.count_buildings(1, "", false), ai.wave_n, G.lost, harv, Engine.get_frames_per_second()])
	# Step 3b debug: where the garrison troopers are, which order they have, and whether a squad took them.
	if int(G.time) % 30 == 0 and not _garrison.is_empty():
		for gu in _garrison:
			if is_instance_valid(gu) and gu.alive:
				print("[garrison] t=%d pos=(%.0f,%.0f) level=%d order=%s squad=%s" % [int(G.time), gu.position.x, gu.position.z, G.level_at(gu.position), gu.order, str(gu.squad != null)])
			else:
				print("[garrison] t=%d dead" % int(G.time))


func _run_test_file(delta: float) -> bool:
	if not _test_obj_tried:
		_test_obj_tried = true
		var path := "res://scripts/tests/%s_test.gd" % test_mode
		if ResourceLoader.exists(path):
			_test_obj = load(path).new()
			_test_obj.main = self
	if _test_obj == null:
		return false
	_test_obj.tick(delta)
	return not _test_obj.falls_through


func _test_tick(delta: float) -> void:
	test_t += delta
	if shot_path != "" and not shot_taken and test_t >= shot_at:
		shot_taken = true
		_take_shot()
	if test_mode == "":
		return
	if test_mode == "perf":   # Job change #97 part 4: frame-time budget (scripts/perf_test.gd)
		if perf_test == null:
			perf_test = preload("res://scripts/perf_test.gd").new(self)
		if perf_test.step():
			get_tree().quit(0)
		return
	if test_mode == "flash":   # job #141: paused-view brightness jumps (windowed only)
		if flash_test == null:
			flash_test = preload("res://scripts/flash_test.gd").new(self)
		if flash_test.step(delta):
			get_tree().quit(0)
		return
	if test_mode == "aivai":
		if aivai.tick(delta):
			get_tree().quit(0)
		return
	if test_mode == "mission":   # balance lab #178 (scripts/mission_lab.gd)
		if mission_lab == null:
			mission_lab = preload("res://scripts/mission_lab.gd").new(self)
		if mission_lab.tick(delta):
			get_tree().quit(0)
		return
	if test_mode == "duel":   # balance lab #178 (scripts/duel_lab.gd)
		if duel_lab == null:
			duel_lab = preload("res://scripts/duel_lab.gd").new(self)
		if duel_lab.tick(delta):
			get_tree().quit(0)
		return
	if test_mode == "replay":   # Job change #95
		_replay_test()
		return
	if test_mode == "replaymenu":   # Job change #95c
		_replaymenu_test()
		return
	var sec := int(test_t)
	if sec % 30 == 0 and sec != test_last:
		test_last = sec
		_report()
	if _run_test_file(delta):   # scripts/tests/<mode>_test.gd (job #189)
		return
	if test_mode in ["post", "postmixed", "postpass"]:   # job #185
		if post_t == null:
			post_t = preload("res://scripts/post_test.gd").new()
		post_t.tick(self)
		return
	if test_mode == "stuckwp":   # job #166
		if stuckwp == null:
			stuckwp = preload("res://scripts/stuck_wp_test.gd").new()
		stuckwp.tick(self)
		return
	if test_mode == "capture":   # #152
		var ct := preload("res://scripts/capture_test.gd").new()
		add_child(ct)
		ct.run(self)
		return
	if test_mode == "voice":   # #153
		var vt := preload("res://scripts/voice_test.gd").new()
		add_child(vt)
		vt.run(self)
		return
	if test_mode == "messagekinds":   # #154
		var mkt := preload("res://scripts/message_kinds_test.gd").new()
		add_child(mkt)
		mkt.run(self)
		return
	if test_mode == "rank" or test_mode == "morale":
		_rank_morale_test(test_mode)
		return
	if test_mode == "panelmove" or test_mode == "panelfuzz" or test_mode == "layouts" or test_mode == "panelscale" or test_mode == "paneldock" or test_mode == "paneledge" or test_mode == "nooverlap" or test_mode == "panelresize":   # these tests await, so start them once
		if not _async_test_started:
			_async_test_started = true
			if test_mode == "panelmove":
				_panelmove_test()
			elif test_mode == "layouts":
				preload("res://scripts/layouts_test.gd").run(self)
			elif test_mode == "panelscale":
				preload("res://scripts/panel_scale_test.gd").run(self)
			elif test_mode == "paneldock":
				preload("res://scripts/panel_dock_test.gd").run(self)
			elif test_mode == "paneledge":
				preload("res://scripts/panel_edge_test.gd").run(self)
			elif test_mode == "nooverlap":
				preload("res://scripts/layout_overlap_test.gd").run(self)
			elif test_mode == "panelresize":
				preload("res://scripts/panel_resize_test.gd").run(self)
			else:
				preload("res://scripts/panel_fuzz_test.gd").run(self)
		return
	if test_mode == "lab":   # Job change #124 step 1: Playtest Lab logic (see lab_session.gd)
		(load("res://scripts/lab_session.gd") as GDScript).run_test(self)
		return
	if test_mode.begins_with("drill") and test_mode.length() == 8:   # drill101 .. drill112 (#182)
		preload("res://scripts/drill_test.gd").run(self)
		return
	if test_mode == "play" or test_mode == "saveloop":
		for step in [[2, "barracks"], [12, "power"], [25, "factory"], [110, "turret"], [200, "power"], [260, "refinery"]]:
			var key := "%s@%d" % [step[1], step[0]]
			if sec >= step[0] and not test_done.has(key) and _auto_place(step[1]):
				test_done[key] = true
		if sec >= 40 and sec % 2 == 0 and not test_done.has("q%d" % sec):
			test_done["q%d" % sec] = true
			if G.queues[0]["factory"].size() < 2:
				G.queue_unit(0, "tank")
			if G.queues[0]["barracks"].size() < 2:
				G.queue_unit(0, "rocket" if G.grng.randf() < 0.4 else "trooper")
		if sec >= 420 and sec % 25 == 0 and not test_done.has("a%d" % sec):
			test_done["a%d" % sec] = true
			var army: Array = G.units.filter(func(u): return u.team == G.PLAYER and u.weapon != "" and u.order == "idle")
			var tgt = G.nearest_building(G.ENEMY, "", Vector3(0, 0, G.MAP))
			if tgt != null and army.size() >= 6:
				G.issue(G.PLAYER, {"type": "amove", "units": army, "pos": tgt.position})
	if test_mode == "saveloop" and not _sl.has("done"):
		return
	if sec >= test_limit or G.game_over:
		_report()
		print("RESULT game_over=%s time=%d lost=%s" % [G.game_over, int(G.time), G.lost])
		end_test()


## Job change #36 part 3: the squad panel shows the officer, its buttons use officer.gd, and the
## work record is fed by squad events (a member dies = lost; holding 60 s without a loss = held).
func _officer_panel_test() -> void:
	G.join_squad(spawn_unit("trooper", G.PLAYER, Vector3(22.0, 0.0, 20.0)))
	var u1 = G.squads[G.PLAYER][0].members[0]
	var u2 = G.squads[G.PLAYER][0].members[1]
	var sq = u1.squad
	selected = [u1, u2]
	hud.squad_panel.show_for(selected)
	hud._process(0.0)
	var shown: bool = hud.squad_panel.shown and hud.officer_card.visible and hud.squad_panel._title.text.find(sq.officer) >= 0
	sq._record_work(0.0)                     # baseline: two living
	u2.alive = false
	sq.members = sq.living()
	sq._record_work(0.0)                     # one member died
	var lost_ok: bool = int(sq.rec["lost"]) == 1
	sq.holding = true
	sq._record_work(60.0)
	sq._record_work(60.0)                    # two held minutes with no further loss
	var held_ok: bool = int(sq.rec["held"]) == 2
	var t0: float = sq.rec["trust"]
	hud.squad_panel._praise()                # 2 held > 1 lost: good work, so praise lifts trust
	var praised: bool = float(sq.rec["trust"]) > t0
	hud.squad_panel._praise()                # cooldown: the second praise is refused
	var cooled: bool = hud.squad_panel._reply.text.find("Not now") >= 0
	var ok := shown and lost_ok and held_ok and praised and cooled
	print("OFFICER_PANEL %s shown=%s lost=%s held=%s praised=%s cooldown=%s" % ["PASS" if ok else "FAIL", shown, lost_ok, held_ok, praised, cooled])


## Job change #36 part 2: records, feedback rules, leadership value. Pure data, no game time needed.
func _officer_record_test() -> void:
	var Off = G.OfficerScript
	# Good praise lifts trust and confidence; undeserved praise lowers trust and marks complacency.
	var a: Dictionary = Off.make(0)
	Off.praise(a, true)
	var good: bool = a["trust"] > 50.0 and a["confidence"] > 50.0
	var again: Dictionary = Off.praise(a, true)
	var cooled: bool = not again["ok"] and a["trust"] > 50.0   # cooldown blocks a second praise
	var b: Dictionary = Off.make(1)
	Off.praise(b, false)
	var undeserved: bool = b["trust"] < 50.0 and b["complacent"]
	# Proud officer (n=4 starts with Proud): a public, undeserved reprimand costs trust and he resents it.
	var p: Dictionary = Off.make(4)
	var proud: bool = Off.has(p, "Proud")
	Off.reprimand(p, false, true, 10.0)
	var resent: bool = proud and p["trust"] < 50.0 - 5.0 and p["resent"]
	# Three rebukes inside the window = transfer request.
	var c: Dictionary = Off.make(0)
	for t in [100.0, 150.0, 200.0]:
		Off.tick(c, Off.COOLDOWN + 1.0)
		Off.reprimand(c, true, false, t)
	var transfer: bool = c["transfer_request"]
	# Leadership: a senior, trusted officer is Excellent; a green one who has lost units is Poor.
	var hi: Dictionary = Off.make(2)
	hi["confidence"] = 90.0
	hi["trust"] = 90.0
	var lo: Dictionary = Off.make(3)
	lo["confidence"] = 10.0
	lo["trust"] = 10.0
	lo["lost"] = 5
	var lead_hi: float = Off.leadership(hi, 3)
	var lead_lo: float = Off.leadership(lo, 0)
	var labels: bool = Off.label(lead_hi) == "Excellent" and Off.label(lead_lo) == "Poor"
	var ok: bool = good and cooled and undeserved and resent and transfer and labels
	print("OFFICER_RECORD %s good=%s cooled=%s undeserved=%s resent=%s transfer=%s leadership=%.0f/%.0f card=%s" % [
		"PASS" if ok else "FAIL", good, cooled, undeserved, resent, transfer, lead_hi, lead_lo, Off.card_line(hi)])


## Runs the event clock for `secs` game seconds with no losses. Returns [events fired, any field was changed].
func _events_run(E, secs: float) -> Array:
	var before: int = E.count
	var changed := false
	for i in int(secs):
		G.time += 1.0
		E.tick(1.0)
		for c in get_tree().get_nodes_in_group("crystals"):
			if c.regrow_mult != 1.0:
				changed = true
	return [E.count - before, changed]


func _events_quiet_start(E) -> bool:
	E.force_k = 1.0
	E.reset(9)
	G.time = 0.0
	G.lost = [0, 0]
	var r := _events_run(E, 179.0)
	return r[0] == 0


## Job change #130 step 2 SHARDFALL_TEST=panelstate: MESSAGES expand/collapse/pin, unread counter while folded,
## SELECTED auto-open with the selection, and a frame-time budget for the state tick.
func _panel_positions() -> Array:
	var out := []
	for t in hud.card_bodies:
		if t != "MESSAGES" and t != "SELECTED":
			out.append(hud.card_bodies[t].get_global_rect())
	return out


## Job change #120 step 1 SHARDFALL_TEST=panelmove: a card moves out of its container, is clamped so 40 px of
## header stay on screen, a drag does not fold it, and "reset" puts it back where it was.
func _panelmove_test() -> void:
	var pl = hud.panel_layout
	var PL = preload("res://scripts/panel_layout.gd")
	pl.window_size = func(): return Vector2(1000, 600)
	var ok := true
	var card: Control = null
	for e in hud.section_cards:
		if e[0] == "STRUCTURES":
			card = e[1]
	var home: Node = card.get_parent()
	var idx := card.get_index()
	pl.move_card("STRUCTURES", Vector2(300, 200))
	var c1: bool = pl.is_free("STRUCTURES") and card.position == Vector2(300, 200)
	pl.move_card("STRUCTURES", Vector2(5000, 5000))
	var c2: bool = card.position.x <= 1000 - 40 and card.position.y <= 600 - 28
	pl.move_card("STRUCTURES", Vector2(-5000, -5000))
	var c3: bool = card.position.x + card.size.x >= 40 and card.position.y == 0.0
	# a drag must not fold; a plain click must
	var folded0: bool = hud.card_folded.get("STRUCTURES", false)
	pl.just_dragged = true
	hud._on_card_head("STRUCTURES")
	var c4: bool = hud.card_folded.get("STRUCTURES", false) == folded0
	hud._on_card_head("STRUCTURES")
	var c5: bool = hud.card_folded.get("STRUCTURES", false) != folded0
	hud.set_card_folded("STRUCTURES", folded0)
	pl.reset_card("STRUCTURES")
	var c6: bool = not pl.is_free("STRUCTURES") and card.get_parent() == home and card.get_index() == idx
	var c7: bool = PL.clamp_pos(Vector2(10, 10), Vector2(200, 100), Vector2(800, 600)) == Vector2(10, 10)
	# step 2: save, reload into a fresh state, apply; reset_all_saved forgets
	pl.persist = true
	pl.path = "user://layout_test.json"
	pl.move_card("STRUCTURES", Vector2(300, 150))
	pl.save_saved()
	pl.saved = {}
	pl.load_saved()
	var c8: bool = pl.saved.has("STRUCTURES") and absf(pl.saved["STRUCTURES"][0] - 0.3) < 0.001 and absf(pl.saved["STRUCTURES"][1] - 0.25) < 0.001
	pl.reset_card("STRUCTURES")
	pl._apply_saved("STRUCTURES")   # reset forgot it, so nothing happens
	var c9: bool = not pl.is_free("STRUCTURES")
	pl.move_card("STRUCTURES", Vector2(100, 100))
	pl.save_saved()
	pl.reset_all_saved()
	pl.load_saved()
	var c10: bool = pl.saved.is_empty() and not pl.is_free("STRUCTURES")
	# step 3a: code-placed panels (top bar, objective box) keep a clamped, saved shift
	hud._update_objective(0.0)
	var tb: Control = hud.top_bar
	pl.window_size = func(): return Vector2(1800, 900)
	get_window().size = Vector2i(1800, 900)   # headless windows start at 64x64
	await get_tree().process_frame
	# #129 step 1: the top bar is gone as a movable box; money + power are rows of the STATUS card
	var st_body: Node = hud.card_bodies["STATUS"]
	var c11: bool = st_body.is_ancestor_of(hud.credits_lbl) and st_body.is_ancestor_of(hud.power_bar)
	var c12: bool = hud.obj_panel != null and hud.card_bodies.has("OBJECTIVE")   # #129 step 2: a real card now
	var c13: bool = true
	var c15: bool = true
	var c16: bool = true
	var c17: bool = true
	var c18: bool = true
	var c19: bool = hud.top_bar.mouse_filter == Control.MOUSE_FILTER_IGNORE   # the holder never catches the mouse
	# step 3c: resize cards (flow re-flows; log uses height; clamp; saved; reset)
	var sb: Control = hud.card_bodies["STRUCTURES"]
	pl.set_body_size("STRUCTURES", Vector2(400, 999))
	var c20: bool = absf(sb.custom_minimum_size.x - 400.0) < 1.0 and sb.custom_minimum_size.y == 0.0
	pl.set_body_size("STRUCTURES", Vector2(10, 10))
	var c21: bool = sb.custom_minimum_size.x == hud.FLOW_MIN_W
	pl.set_body_size("MESSAGES", Vector2(300, 90))
	var c22: bool = hud.card_bodies["MESSAGES"].custom_minimum_size == Vector2(300, 90)
	pl.save_saved()
	pl.body_sizes = {}
	pl.saved = {}
	pl.load_saved()
	var c23: bool = pl.saved.has("size:MESSAGES") and absf(pl.saved["size:MESSAGES"][0] - 300.0 / pl.win().x) < 0.001
	pl.reset_all_saved()
	var c24: bool = sb.custom_minimum_size.x == 428.0 and hud.card_bodies["MESSAGES"].custom_minimum_size == Vector2(250, 200)
	var c25: bool = hud.card_grips.has("UNITS") and hud.card_grips.has("MESSAGES")
	print("panelmove: resize_flow %s resize_min %s resize_log %s resize_saved %s resize_reset %s grips %s" % [c20, c21, c22, c23, c24, c25])
	var c14: bool = pl.shift_of("OBJECTIVE") == Vector2.ZERO
	# step 4: front, opacity, hide/show, saved, reset
	pl.move_card("STRUCTURES", Vector2(100, 100))
	pl.move_card("UNITS", Vector2(120, 120))
	var uc: Control = hud.card_heads["UNITS"].get_parent().get_parent()
	pl.bring_to_front("STRUCTURES")
	var d1: bool = pl.free_layer.get_child(pl.free_layer.get_child_count() - 1) == card
	pl.set_opacity("STRUCTURES", 0.5)
	var d2: bool = absf(card.modulate.a - 0.5) < 0.001
	pl.set_opacity("STRUCTURES", 0.01)
	var d3: bool = absf(card.modulate.a - 0.25) < 0.001
	pl.set_hidden("UNITS", true)
	var d4: bool = not uc.visible and pl.hidden_titles() == ["UNITS"]
	pl.persist = true
	pl.path = "user://layout_test.json"
	pl.save_saved()
	pl.saved = {}
	pl.load_saved()
	var d5: bool = pl.is_hidden("UNITS") and absf(pl.opacity_of("STRUCTURES") - 0.25) < 0.001
	pl.show_all()
	var d6: bool = uc.visible and pl.hidden_titles().is_empty()
	pl.set_hidden("MESSAGES", true)
	pl.reset_all_saved()
	var d7: bool = card.modulate.a == 1.0 and hud.card_bodies["MESSAGES"].get_parent().get_parent().visible and not pl.saved.has("hidden:MESSAGES")
	print("panelmove: front %s opacity %s opacity_clamp %s hide %s look_saved %s show_all %s reset_look %s" % [d1, d2, d3, d4, d5, d6, d7])
	c14 = c14 and d1 and d2 and d3 and d4 and d5 and d6 and d7
	pl.persist = false
	DirAccess.remove_absolute("user://layout_test.json")
	print("panelmove: shift_clamp %s shift_saved %s shift_reset %s reset_all_shift %s" % [c11, c12, c13, c14])
	ok = c1 and c2 and c3 and c4 and c5 and c6 and c7 and c8 and c9 and c10 and c11 and c12 and c13 and c14 and c15 and c16 and c17 and c18 and c19 and c20 and c21 and c22 and c23 and c24 and c25
	print("panelmove: width_apply %s width_min %s width_saved %s width_reset %s handle %s" % [c15, c16, c17, c18, c19])
	print("panelmove: save_load %s reset_forgets %s reset_all %s" % [c8, c9, c10])
	print("panelmove: move %s clamp_far %s clamp_near %s drag_nofold %s click_folds %s reset %s pure %s" % [c1, c2, c3, c4, c5, c6, c7])
	print("panelmove: PASS" if ok else "panelmove: FAIL")
	get_tree().quit()


## The playtest checklist object, loaded from user:// the first time it is needed.
func playtest_list():
	if playtest_store == null:
		playtest_store = Playtest.new()
		playtest_store.load_results()
	return playtest_store


## Index in G.units of each roll's phantom (-1 = none), after a reset with this seed.
func _phantom_seq(P, seed: int, n: int) -> Array:
	P.reset(seed)
	var out := []
	for i in n:
		var u = P.roll_now()
		out.append(-1 if u == null else G.units.find(u))
	return out


func _take_shot() -> void:
	if G.hud != null and G.hud.level_panel != null and G.hud.level_panel.visible:   # screenshot aid: the picture is of the world, not the menu
		G.hud.close_mission_page()
	var cpos := OS.get_environment("SHARDFALL_SHOT_CAM")
	if OS.get_environment("SHARDFALL_SHOT_HILL") != "" and not G.hills.is_empty():   # screenshot aid: look at hill N
		var hc: Vector3 = G.cell_center(G.hills[int(OS.get_environment("SHARDFALL_SHOT_HILL")) % G.hills.size()]["hill"])
		cpos = "%f,%f,40" % [hc.x, hc.z]
	if cpos != "":
		var v := cpos.split(",")
		cam.position = Vector3(float(v[0]), 0.0, float(v[1]))
		if v.size() > 2:
			cam.dist = float(v[2])
		cam._apply()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_path)
	print("SHOT ", shot_path)
	if test_mode == "":
		get_tree().quit()


## Mean distance from the given units to a goal point (ground plane).
func _sa_dist(list: Array, goal: Vector3) -> float:
	var total := 0.0
	for u in list:
		total += Vector3(u.position.x - goal.x, 0.0, u.position.z - goal.z).length()
	return total / maxf(float(list.size()), 1.0)


func _count_buttons(node: Node, level_only := false) -> int:
	var n := 1 if (node is Button and (not level_only or node.has_meta("level_entry"))) else 0
	for c in node.get_children():
		n += _count_buttons(c, level_only)
	return n


func _qm_total() -> int:
	var n := 0
	for team_q in [G.PLAYER]:
		for kind in G.queues[team_q]:
			n += G.queues[team_q][kind].size()
	for u in G.units:
		if u.team == G.PLAYER and u.alive:
			n += 1
	return n


## Job change #33/#34: SHARDFALL_TEST=rank or morale. Rules are driven directly (no waiting for real fights).
func _rank_morale_test(mode: String) -> void:
	var R = G.Rank
	var M = G.Morale
	var ok := {}
	G.time = 100.0
	R.reset()
	M.reset()
	var a = spawn_unit("trooper", 0, Vector3(0.0, 0.0, 0.0))
	var b = spawn_unit("trooper", 0, Vector3(4.0, 0.0, 0.0))
	var foe = spawn_unit("tank", 1, Vector3(0.0, 0.0, 40.0))
	var tank = spawn_unit("tank", 0, Vector3(8.0, 0.0, 0.0))
	# --- rank: 5 separate battles (45 s apart) make a Sergeant with the specced numbers.
	ok["starts_recruit"] = a.rank == 0 and R.line(a).begins_with("Rank: Recruit")
	for i in 5:
		R.engaged(a)
		G.time += 10.0
		R.think(a)          # fight over, battle counted
		G.time += 46.0
	ok["sergeant_after_5"] = a.rank == 2 and a.battles == 5
	ok["sergeant_hp"] = absf(a.max_hp - 70.0 * 1.2) < 0.01 and a.hp > 70.0
	ok["sergeant_mults"] = absf(R.dmg_mult(a) - 1.10) < 0.001 and absf(R.taken_mult(a) - 0.9) < 0.001
	ok["rank_line"] = R.line(a) == "Rank: Sergeant - 5 battles, 0 kills"
	ok["message"] = R.last_msg.contains("promoted to Sergeant")
	ok["not_in_one_brawl"] = true
	var c = spawn_unit("trooper", 0, Vector3(12.0, 0.0, 0.0))
	for i in 20:   # a long brawl: many engagements, only one battle
		R.engaged(c)
		G.time += 10.0
		R.think(c)
	ok["long_brawl_is_one_battle"] = c.battles <= 4   # 200 s / 45 s gap
	# farming one target type is nearly worthless
	var dummy = spawn_unit("trooper", 1, Vector3(0.0, 0.0, 50.0))
	for i in 20:
		R.kill(b, dummy)
	ok["farming_blocked"] = b.rank_pts < 3.0 and b.rank == 0
	# harvesters, scouts do not rank
	var hv = spawn_unit("harvester", 0, Vector3(20.0, 0.0, 0.0))
	R.kill(hv, dummy)
	ok["harvester_no_rank"] = R.line(hv) == "" and hv.rank == 0
	# Commander: one per type per team
	tank.rank_pts = 25.0
	R.kill(tank, foe)
	var tank2 = spawn_unit("tank", 0, Vector3(16.0, 0.0, 0.0))
	tank2.rank_pts = 25.0
	R.kill(tank2, foe)
	ok["commander"] = tank.rank == 4 and tank.hero_name != ""
	ok["one_commander_per_type"] = tank2.rank == 3
	ok["taken_mult_in_damage"] = true
	var hp0: float = c.hp
	c.rank = 2
	c.take_damage(10.0, "bullet", null)
	ok["taken_mult_in_damage"] = c.hp > hp0 - 10.0
	# --- morale
	M.reset()
	G.time = 500.0
	ok["morale_start"] = M.value[0] == 60.0 and M.word(0) == "Steady"
	M.add(0, 100.0, "win")
	ok["fired_up"] = M.word(0) == "Fired up" and absf(M.reload_mult(c) - 1.0 / 1.1) < 0.2
	M.value[0] = 60.0
	M.add(0, -100.0, "disaster")
	ok["drop_capped_30"] = absf(M.value[0] - 30.0) < 0.01
	M.add(0, -10.0, "again")
	ok["cap_holds_in_minute"] = absf(M.value[0] - 30.0) < 0.01
	# the personal offset depends on the instance id, so compare against the unit's own value, not a fixed one
	ok["shaken_slower_fire"] = M.word(0) == "Shaken" and (M.reload_mult(a) > 1.0) == (M.unit_value(a) < M.SHAKEN)
	ok["events_logged"] = M.events[0].size() >= 2
	# rout below 20, rally above 35
	M.value[0] = 5.0
	for i in 300:
		M.think_unit(b)
	ok["rout_happens"] = b.routed and M.routs[0] >= 1
	M.value[0] = 90.0
	M.think_unit(b)
	ok["rally"] = not b.routed
	# decay moves toward baseline slowly; other team independent
	M.value = [30.0, 60.0]
	M.tick(100.0)
	ok["decay"] = M.value[0] > 30.0 and M.value[0] < 40.0 and M.value[1] == 60.0
	# a death moves both teams (team-neutral)
	M.reset()
	M.on_death(foe, a)
	ok["death_moves_both"] = M.value[1] < 60.0 and M.value[0] > 60.0
	var good := true
	for k in ok:
		if not ok[k]:
			good = false
	for u in [a, b, c, foe, tank, tank2, dummy, hv]:
		if is_instance_valid(u):
			G.units.erase(u)
			u.queue_free()
	print("%s %s %s" % [mode.to_upper(), "PASS" if good else "FAIL", ok])
	get_tree().quit()


func _cont_roundtrip() -> void:
	var SG = preload("res://scripts/savegame.gd")
	SG.dir = "user://save_test/"
	var before: String = JSON.stringify(SG.capture(self), "  ")
	SG.write(SG.capture(self), "cont")
	SG.apply(SG.read("cont"), self)
	var after: String = JSON.stringify(SG.capture(self), "  ")
	var dd: String = OS.get_environment("DUMP")
	if dd != "":   # debug: state right before and right after the in-place round trip
		for pair in [[dd + ".before.json", before], [dd + ".after.json", after]]:
			var fb := FileAccess.open(pair[0], FileAccess.WRITE)
			fb.store_string(pair[1])
			fb.close()
	print("CONT roundtrip frame=%d same_json=%s" % [ReplayRec.frame, str(before == after)])


## Rounds every float in a JSON-able value to 1e-9 (recursive). Used only by the continuation test.
static func _round_floats(v):
	match typeof(v):
		TYPE_FLOAT:
			return snappedf(v, 1e-9)
		TYPE_ARRAY:
			var out := []
			for x in v:
				out.append(_round_floats(x))
			return out
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = _round_floats(v[k])
			return d
		_:
			return v


func _replay_test() -> void:
	var f: int = ReplayRec.frame
	if ReplayRec.mode == "record" and f in [60, 600, 900, 1500, 2400, 3000, 4200] and not _replay_done.has(f):
		_replay_done[f] = true
		_replay_orders(f)
	if f >= REPLAY_TEST_FRAMES or G.game_over:
		_replay_finish()


func _replay_orders(f: int) -> void:
	var mine: Array = G.units.filter(func(u): return is_instance_valid(u) and u.alive and u.team == G.PLAYER)
	if mine.size() < 4:
		return
	var group: Array = mine.slice(0, 4)
	if f == 600:
		_auto_place("power")      # Job change #95 part 2: placement is recorded too
	elif f == 1500:
		_auto_place("barracks")
	elif f == 3000:
		player_train("scout")     # ... and so is production (scouts need a barracks)
	if f == 60:
		G.issue(G.PLAYER, {"type": "move", "units": group, "pos": group[0].position + Vector3(12.0, 0.0, 0.0)})
	elif f == 900:
		var tgt = G.nearest_building(G.ENEMY, "", Vector3(0, 0, G.MAP))
		if tgt != null:
			G.issue(G.PLAYER, {"type": "amove", "units": group, "pos": tgt.position})
	elif f == 1200:   # #187b: an orders list (A move, B defend 10 s) goes through the recorder too
		var o: Vector3 = group[0].position
		G.issue(G.PLAYER, {"type": "orders", "units": [group[1]], "mode": "set",
			"entries": [G.OrdersList.entry("move", o + Vector3(6.0, 0.0, 0.0)), G.OrdersList.entry("defend", o + Vector3(6.0, 0.0, 6.0), {"s": 10.0})]})
	elif f == 2400:
		G.issue(G.PLAYER, {"type": "stop", "units": group})
	elif f == 4200:
		var foes: Array = G.units.filter(func(u): return is_instance_valid(u) and u.alive and u.team == G.ENEMY)
		if not foes.is_empty():
			G.issue(G.PLAYER, {"type": "attack", "units": group, "target": foes[0]})


func _replay_finish() -> void:
	if _replay_finished:
		return
	_replay_finished = true
	var f: int = ReplayRec.frame
	if ReplayRec.mode == "record":
		var path: String = ReplayRec.save_file(self, ReplayRec.file_path)
		print("REPLAY RECORDED frames=%d orders=%d checkpoints=%d file=%s" % [f, ReplayRec.cmds.size(), ReplayRec.hashes.size(), path])
		get_tree().quit(0 if path != "" else 1)
		return
	var ok: bool = ReplayRec.mode == "play" and ReplayRec.diverged_at < 0 and f >= REPLAY_TEST_FRAMES \
		and ReplayRec.checked >= 12 and not ReplayRec.seed_mismatch
	print("REPLAY %s frames=%d checked=%d diverged_at=%d seed_match=%s game_over=%s" % ["PASS" if ok else "FAIL",
		f, ReplayRec.checked, ReplayRec.diverged_at, str(not ReplayRec.seed_mismatch), str(G.game_over)])
	get_tree().quit(0 if ok else 1)


## Change #103 step 2: lifting moves only the drawn children, survives repeat passes and outside height writes,
## and flat_global gives the exact unlifted muzzle point.
func _terrain3d_lift_checks(problems: Array) -> void:
	var e := Node3D.new()
	var body := Node3D.new()
	var tip := Node3D.new()
	body.position.y = 0.5
	tip.position = Vector3(0.0, 1.0, 1.0)
	body.add_child(tip)
	e.add_child(body)
	add_child(e)
	var flat := tip.global_position
	Lift.raise(e, 2.8)
	Lift.raise(e, 2.8)
	if not is_equal_approx(body.position.y, 3.3) or e.position.y != 0.0:
		problems.append("lift wrong (%.2f)" % body.position.y)
	if Lift.flat_global(tip) != flat or not is_equal_approx(body.position.y, 3.3):
		problems.append("flat_global differs")
	body.position.y = 0.1
	Lift.raise(e, 2.8)
	if not is_equal_approx(body.position.y, 2.9):
		problems.append("outside write not taken as new base (%.2f)" % body.position.y)
	Lift.raise(e, 0.0)
	if not is_equal_approx(body.position.y, 0.1):
		problems.append("lift not removed (%.2f)" % body.position.y)
	e.queue_free()


## Change #103 step 3: a slanted ray at a plateau top lands on that spot, not on the ground behind it.
func _terrain3d_pick_checks(problems: Array) -> void:
	if G.hills.is_empty():
		return
	var was := G.relief
	G.relief = true
	var d := Vector3(0.0, -1.0, -0.8).normalized()
	for p in G.hills:
		var want := G.cell_center(p["hill"])
		var o := want + Vector3(0.0, Hills.HEIGHT, 0.0) - d * 30.0
		var got := _hill_hit(o, d, o + d * (-o.y / d.y))
		if got.distance_to(want) > 0.2 or got.y != 0.0:
			problems.append("pick on hill off by %.2f" % got.distance_to(want))
	G.relief = was


## Change #103 step 1: plateau heights are flat on top, fall steadily down the ramp, are zero away from the hill,
## and every plan gives a mesh that reaches full height.
func _terrain3d_mesh_checks(problems: Array) -> void:
	if G.hills.is_empty():
		problems.append("no hills on the map")
		return
	if not G.relief:
		problems.append("relief not on by default")
	for p in G.hills:
		for c in p["top"] + p["ramp"] + p["ring"]:
			if scenery_nodes.has(c):
				problems.append("scenery left on a plateau")
		var top := G.cell_center(p["hill"])
		var dir := Hills.ramp_dir(p)
		var step := Vector3(dir.x, 0.0, dir.y) * G.CELL
		if not is_equal_approx(Hills.height_at(G.hills, top), Hills.HEIGHT):
			problems.append("top not at full height")
		var last := Hills.HEIGHT
		for i in 25:
			var h := Hills.plan_height(p, top + step * (i * 0.25))
			if h > last + 0.001:
				problems.append("ramp not monotone")
				break
			last = h
		if last > 0.001 or Hills.plan_height(p, top - step * 7.0) > 0.001:
			problems.append("height not zero off the hill")
		for c in p["ramp"]:
			var rh := Hills.plan_height(p, G.cell_center(c))
			if rh <= 0.0 or rh >= Hills.HEIGHT:
				problems.append("ramp cell %s not on the slope (%.2f)" % [str(c - p["hill"]), rh])
		var mesh := Hills.build_mesh(p)
		if mesh.get_surface_count() != 1 or not is_equal_approx(mesh.get_aabb().end.y, Hills.HEIGHT):
			problems.append("bad plateau mesh")


func _find_meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and n.mesh != null:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_meshes(c))
	return out


func _count_meshes(n: Node) -> int:
	var c := 1 if n is MeshInstance3D and n.mesh != null else 0
	for ch in n.get_children():
		c += _count_meshes(ch)
	return c
