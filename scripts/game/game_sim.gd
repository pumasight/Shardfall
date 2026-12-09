# Shardfall - GPL-3.0-or-later
# Per-frame loop: physics tick, fog and ghosts, level hints, win/lose. (layer of the main scene script, see docs/ARCHITECTURE.md)
extends "res://scripts/game/game_input.gd"

func _physics_process(delta: float) -> void:
	G.rebuild_hash()
	if LevelsScript.pending_load != "":
		var slot: String = LevelsScript.pending_load
		LevelsScript.pending_load = ""
		_quickload(slot)
	if not G.game_over and not G.paused:
		ReplayRec.before_tick()
		G.tick(delta * G.sim_speed)
		ReplayRec.after_tick(self)
		idle_watch.tick(delta * G.sim_speed, groups)
		if skip.on:
			_skip_check(delta)
		elif ReplayRec.mode != "play":
			_fight_check(delta)
		_level_hints()
		preload("res://scripts/drills.gd").tick(delta * G.sim_speed)   # #182: scripted waves, hold timer
		_tips_tick(delta)
		_playtest_nag()
		_lab_boot()
		_autosave_check()
		fog_t -= delta
		if _fog_half:
			_fog_half = false
			_update_fog_b()   # #196: second half of the fog update, one tick after the first
		elif fog_t <= 0.0:
			fog_t = 0.2
			_update_fog_a()
			_fog_half = true
		end_t -= delta
		if end_t <= 0.0:
			end_t = 1.0
			_check_end()
	selected = selected.filter(func(e): return is_instance_valid(e) and e.alive)
	_update_chip()
	_update_replay_bar()
	_test_tick(delta)
	ReplayRec.after_frame(self)   # Job change #95: replay orders land where player input does


## Where the follow camera should look: the middle of the selection, or null when nothing is selected.
func _follow_target() -> Variant:
	var sum := Vector3.ZERO
	var n := 0
	for e in selected:
		if is_instance_valid(e) and e.alive:
			sum += e.position
			n += 1
	return null if n == 0 else sum / float(n)


func _process(_delta: float) -> void:
	# Visuals only: the sim never reads these, and headless test runs skip them.
	if menu_backdrop:
		_hide_menu_world()
	if cam.follow_dropped:
		cam.follow_dropped = false
		G.hud.message("Follow selection off (you moved the camera)", Color(0.7, 0.9, 1.0))
	# The PAUSED banner sits at the screen centre-top, clear of the side column (#129 step 2).
	if pause_label != null and pause_label.visible:
		var py := 70.0
		pause_label.offset_top = py
		pause_label.offset_bottom = py + 44.0
	if test_mode == "":
		_clear_stuck_mouse()
	_refresh_mode_banner()
	# Job #98c: one "Map edge" note per 4 s when the camera hits the map clamp while the cursor pushes.
	_edge_cue_cool = maxf(_edge_cue_cool - _delta, 0.0)
	if cam.edge_cue_pending:
		cam.edge_cue_pending = false
		if _edge_cue_cool <= 0.0 and test_mode == "":
			hud.message("Map edge", Color(0.7, 0.8, 1.0))
			_edge_cue_cool = 4.0
	if sky_env != null and test_mode == "":
		sky_t -= _delta
		sky_acc += _delta
		if sky_t <= 0.0:
			sky_t = 0.1
			SkyView.update(sky_env, sky_sun, sky_acc)
			sky_acc = 0.0
			FogBanks.update(fog_banks, G.Weather.on() and G.Weather.state == G.Weather.HEAVY_FOG and G.Features.fog_look() == "patchy")
	var mp := get_viewport().get_mouse_position()
	if info_on:
		hud.show_info(_info_text_at(mp, false), mp)
	elif test_mode == "" and G.Features.hover_mode() == "tag":
		_hover_tick(_delta, mp)
	if mode == "place" and ghost != null:
		var s: Vector2i = G.BUILDINGS[place_kind]["size"]
		var gp := ground_at(get_viewport().get_mouse_position())
		place_c0 = Vector2i(roundi(gp.x / G.CELL - s.x * 0.5), roundi(gp.z / G.CELL - s.y * 0.5))
		ghost.position = G.lifted(Vector3((place_c0.x + s.x * 0.5) * G.CELL, 0.0, (place_c0.y + s.y * 0.5) * G.CELL)) + Vector3(0.0, 0.75, 0.0)
		place_ok = _valid_place(place_kind, place_c0)
		ghost_mat.albedo_color = Color(0.3, 1.0, 0.4, 0.4) if place_ok else Color(1.0, 0.3, 0.3, 0.4)
		_spot_t -= _delta
		if _spot_t <= 0.0:
			_spot_t = 1.0
			refresh_spots()
	if mode == "":
		_uspot_t -= _delta
		if _uspot_t <= 0.0:
			_uspot_t = 1.0
			refresh_unit_spots()
	elif not unit_spots.is_empty():
		unit_spots = []


var _fog_half := false
var _fog_eyes: Array = []
var _fog_ground: Array = []


## Tests and loaders call this: both halves at once.
func _update_fog() -> void:
	_update_fog_a()
	_update_fog_b()


## Half A (#196): collect the player's eyes, stamp explored area and the shroud.
func _update_fog_a() -> void:
	var eyes: Array = []
	var ground_eyes: Array = []  # Change #47b: everything except aerial scouts (they cannot see under canopy)
	for u in G.units:
		if u.team == G.PLAYER:
			eyes.append([u.position, u.sight_now()])
			if u.kind != "airscout":
				ground_eyes.append([u.position, u.sight_now()])
	for b in G.buildings:
		if b.team == G.PLAYER:
			eyes.append([b.position, float(b.stats["sight"]) + b.radius])
			ground_eyes.append([b.position, float(b.stats["sight"]) + b.radius])
	G.stamp_explored(eyes)
	shroud.stamp(eyes)
	shroud.refresh()
	_fog_eyes = eyes
	_fog_ground = ground_eyes


## Half B (#196): who is spotted, ghosts, spies (uses the eyes from half A).
func _update_fog_b() -> void:
	var eyes: Array = _fog_eyes
	var ground_eyes: Array = _fog_ground
	# Change #47 step 2: inside forest, enemies are seen only within FOREST_SIGHT (same rule for every forest map).
	var short_eyes := _short_eyes(eyes)
	var short_ground := _short_eyes(ground_eyes)
	for u in G.units:
		if u.team == G.ENEMY:
			var on_canopy := G.in_canopy(u.position)
			u.visible = _spotted(ground_eyes if on_canopy else eyes, u.position, u.radius)
			if u.visible and G.in_forest(u.position):
				u.visible = _spotted(short_ground if on_canopy else short_eyes, u.position, u.radius)
	for b in G.buildings:
		if b.team == G.ENEMY and b.stats.has("popup") and not b.constructing:
			# Popup turrets are only seen while up, and forgotten again when they retract.
			b.seen = b.up_t >= 0.5 and (b.seen or _spotted(eyes, b.position, b.radius))
			b.visible = b.seen
		elif b.team == G.ENEMY and not b.seen and _spotted(eyes, b.position, b.radius):
			b.seen = true
			b.visible = true
	_update_ghosts()
	_update_spies()


## Change #47 step 2: eyes with their sight capped at the forest sight range.
func _short_eyes(list: Array) -> Array:
	var out := []
	for e in list:
		out.append([e[0], minf(e[1], G.FOREST_SIGHT)])
	return out


func _update_ghosts() -> void:
	for u in G.units:
		if u.team == G.ENEMY and u.visible:
			last_seen[u.get_instance_id()] = {"unit": u, "pos": u.position, "t": G.time}
	for id in last_seen.keys():
		var g: Dictionary = last_seen[id]
		var u = g["unit"]
		var age: float = G.time - float(g["t"])
		if not is_instance_valid(u) or not u.alive or u.visible or age > GHOST_LIFE:
			if g.has("node") and is_instance_valid(g["node"]):
				g["node"].queue_free()
			last_seen.erase(id)
			continue
		if not g.has("node"):
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.6
			sm.height = 1.2
			mi.mesh = sm
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			g["node"] = mi
			g["mat"] = m
		var node: MeshInstance3D = g["node"]
		var mat: StandardMaterial3D = g["mat"]
		var pos: Vector3 = g["pos"]
		node.position = pos + Vector3(0.0, 0.9, 0.0)
		var c := Color(1.0, 0.25, 0.2, 0.5 * (1.0 - age / GHOST_LIFE))
		mat.albedo_color = c


func _spotted(eyes: Array, p: Vector3, extra: float) -> bool:
	for e in eyes:
		var r: float = e[1] + extra
		if p.distance_squared_to(e[0]) <= r * r:
			return true
	return false


## Campaign hints: one pop-up at 0 s, 60 s and 120 s of game time. Uses sim time, so pause holds them.
## Job change #79 part 3: once per game, a toast says how many checklist items are untested (F10 opens them).
## Tutorial levels 1-3 are skipped so the first lessons stay clean.
func _playtest_nag() -> void:
	if playtest_nag_done or G.time < 5.0:
		return
	playtest_nag_done = true
	if not level.is_empty() and int(level.get("id", 0)) <= 3:
		return
	var n: int = playtest_list().untested_ids().size()
	hud.set_playtest_badge(n)
	if n > 0:
		hud.message("%d new things to test: press F10" % n, Color(1.0, 0.95, 0.7))


func _level_hints() -> void:
	var hints: Array = level.get("hints", [])
	if hint_next < hints.size() and G.time >= hint_next * 60.0:
		hud.show_hint(hints[hint_next])
		hint_next += 1


func _check_end() -> void:
	if test_mode == "duel":
		return
	# Campaign levels use their own win/lose rules (scripts/levels.gd); skirmish uses the rule below.
	if not level.is_empty():
		if _level_cond(level.win):
			_end(true)
		elif _level_cond(level.lose):
			_end(false)
		return
	if G.count_buildings(G.ENEMY, "", false) == 0:
		_end(true)
	elif G.count_buildings(G.PLAYER, "", false) == 0:
		for u in G.units:
			if u.team == G.PLAYER and u.weapon != "":
				return
		_end(false)


## Evaluates one win/lose condition from the level data. Unknown types never fire.
func _level_cond(c: Dictionary) -> bool:
	match c.get("type", ""):
		"credits_earned":
			return G.earned[G.PLAYER] >= int(c.get("amount", 0))
		"destroy_enemy_buildings":
			return G.count_buildings(G.ENEMY, "", false) == 0
		"no_buildings_left":
			return G.count_buildings(G.PLAYER, "", false) == 0
		"no_harvester_and_no_money":
			var harvesters := G.units.filter(func(u): return u.team == G.PLAYER and u.kind == "harvester")
			return harvesters.is_empty() and G.money[G.PLAYER] < 100
	return preload("res://scripts/drills.gd").cond(c)   # tactics drills (#182); unknown types never fire


func _end(win: bool) -> void:
	G.game_over = true
	# Job change #95: every normal game leaves a small replay file in user://replays/.
	if ReplayRec.mode == "live" and test_mode == "":
		ReplayRec.save_file(self, ReplayRec.live_path())
	_cancel_mode()
	# Game recap (#88 slice 1): record the end, write the file, print a RECAP line for tests.
	var result := "won" if win else "lost"
	G.Recap.note("end", "you", "game " + result)
	G.Conscience.finish()
	if test_mode == "" and not ReplayRec.exporting:
		G.Conscience.campaign_save(G.Conscience.level_id())   # #92b: this level joins the campaign record
	var recap_path: String = G.Recap.export(result)
	if test_mode != "":
		print("RECAP file=", recap_path, " entries=", G.Recap.entries.size())
	if test_mode == "" and OS.get_environment("SHARDFALL_LEVEL") == "" and not ReplayRec.exporting:
		G.feat_record_game()
	var t := int(G.time)
	if test_mode == "":
		# Scoreboard (Job change #54): save bests, keep a text copy for the lab, show the screen.
		var d: Dictionary = G.Scoreboard.collect(G, win, level)
		if skirmish_roll != "":
			d["roll"] = skirmish_roll
		G.Scoreboard.save_best(d)
		var f := FileAccess.open(G.Features.dir + "last-scoreboard.txt", FileAccess.WRITE)
		if f != null:
			f.store_string(G.Scoreboard.text(d))
		_announce_end(win, d)
		return
	hud.show_end(win, "Time %d:%02d     Your losses: %d     Enemy losses: %d" % [t / 60, t % 60, G.lost[0], G.lost[1]])


## Job change #105 steps 2 and 4: the outcome is announced at once (log line, banner, cue);
## the result page follows after RESULT_DELAY so the player sees what happened first.
func _announce_end(win: bool, d: Dictionary) -> void:
	hud.log_line("Objective complete" if win else "Objective failed",
		Color(0.6, 1.0, 0.6) if win else Color(1.0, 0.55, 0.45))
	# Job change #105 step 5: the fanfare option. The log line and result page always happen.
	var fan: String = G.Features.fanfare()
	if fan != "off":
		hud.show_result_banner(win, str(level.get("name", "")))
	if G.music != null:
		G.music.sting(win)
	if G.sfx != null and fan == "on":
		G.sfx.play("victory" if win else "defeat", null, -4.0)
	if _end_tween != null and _end_tween.is_valid():
		_end_tween.kill()
	_end_tween = create_tween()
	_end_tween.tween_interval(RESULT_DELAY)
	_end_tween.tween_callback(hud.show_scoreboard.bind(d))


# ---------------------------------------------------------------- input
