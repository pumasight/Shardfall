# Shardfall - GPL-3.0-or-later
# Player input: keys, mouse, selection, orders, squad commands, modes. (layer of the main scene script, see docs/ARCHITECTURE.md)
extends "res://scripts/game/game_dev.gd"

## Job change wheelzoom: the wheel zooms the camera anywhere except over a panel that scrolls
## (F1 help, recap, playtest list). Runs before the GUI, so a STOP control such as the minimap
## or a side-panel button no longer swallows the wheel.
func _input(ev) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	if ev.button_index != MOUSE_BUTTON_WHEEL_UP and ev.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	if G.game_over or _scroll_panel_under(hud, ev.position):
		return
	cam.zoom(-1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0)
	get_viewport().set_input_as_handled()


## True when a visible ScrollContainer under pos can take the wheel.
func _scroll_panel_under(n: Node, pos: Vector2) -> bool:
	for c in n.get_children():
		if c is Control and c.is_visible_in_tree():
			# Only a panel that really has more to scroll keeps the wheel; an empty or short one (the
			# MESSAGES log) lets it zoom the map (Tim 2026-12-03: "if the wheel does nothing, zoom").
			if c is ScrollContainer and c.get_global_rect().has_point(pos):
				var vb: ScrollBar = c.get_v_scroll_bar()
				if vb.max_value > vb.page + 1.0:
					return true
			if _scroll_panel_under(c, pos):
				return true
	return false


func _unhandled_input(ev) -> void:
	# #206: while the TEST strip is showing, F6 / F7 / F8 answer it (Pass / Broken / report something else)
	if ev is InputEventKey and ev.pressed and not ev.echo and test_card != null and test_card.handle_key(ev.keycode):
		get_viewport().set_input_as_handled()
		return
	if cap != null and cap.handle_key(ev):   # #152: Print Screen / Scroll Lock
		return
	if ev is InputEventMouseButton or ev is InputEventKey:
		_last_input_ms = Time.get_ticks_msec()
	if ev is InputEventKey and ev.pressed and preload("res://scripts/keymap.gd").translate(ev.keycode) == KEY_F11:   # Job change #88 slice 3: recap panel
		G.Recap.toggle_panel(hud)
		return
	# Job change #97 part 3: hold the overview key (default "/") to show the keys list. Not while the
	# Controls panel is open, so the key can still be rebound there.
	if ev is InputEventKey and not ev.echo and not hud.controls_open and preload("res://scripts/keymap.gd").translate(ev.keycode) == KEY_SLASH:
		hud.show_overview(ev.pressed)
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and preload("res://scripts/keymap.gd").translate(ev.keycode) == KEY_END:
		_report_start()   # Job change #176
		return
	if G.game_over:
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_R:
			_reload_scene()
		return
	if ev is InputEventMouseButton:   # the wheel zooms in _input (see there)
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				if mode == "" and not unit_spots.is_empty():
					var ui := _unit_spot_at(ev.position)
					if ui >= 0:
						_send_to_unit_spot(ui)
						return
				if mode == "place":
					_spot_pick_at(ev.position)
					_try_place()
					return
				if mode == "post":   # Tim 2026-12-24: the commander panel's "Send to a spot"
					post_click(pick(ev.position), ground_at(ev.position))
					return
				if mode == "squad_attack":
					_attack_selected_squads(ground_at(ev.position))
					if not ev.shift_pressed:
						mode = ""
					return
				if mode == "squad_defend":
					_defend_selected_squads(ground_at(ev.position))
					mode = ""
					return
				if mode == "road_a" or mode == "road_b":
					_road_click(ground_at(ev.position))
					return
				if mode == "ied":
					_plant_ied_at(ground_at(ev.position))
					mode = ""
					return
				if mode == "guard":   # Job change #83: click a friendly unit or building to guard it
					_guard_click(pick(ev.position))
					return
				if mode == "patrol":   # Job change #82: each click adds a patrol point
					var pp := ground_at(ev.position)
					patrol_pts.append(pp)
					G.fx.marker(pp, Color(0.6, 1.0, 0.8))
					return
				if mode == "rally":   # Job change #68: "Set rally point" on the building panel
					set_rally_at(ground_at(ev.position))
					mode = ""
					return
				if mode == "amove":
					G.issue(G.PLAYER, {"type": "amove", "units": _sel_units(), "pos": ground_at(ev.position), "append": ev.shift_pressed})
					G.fx.marker(ground_at(ev.position), Color(1.0, 0.4, 0.3))
					if not ev.shift_pressed:
						mode = ""
					return
				mouse_down = true
				dragging = false
				press_double = ev.double_click
				drag_start = ev.position
			elif mouse_down:
				mouse_down = false
				if dragging:
					_box_select(Rect2(drag_start, ev.position - drag_start).abs(), ev.shift_pressed)
				else:
					_click_select(ev.position, ev.shift_pressed, press_double)
				dragging = false
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			if mode == "patrol":   # Job change #82: right-click ends the point list and starts the patrol
				_finish_patrol()
				return
			# Job change #70: right-click ends the mode AND still gives the order, so the click is never lost.
			if mode != "":
				_cancel_mode()
				hud.message("Mode cancelled", Color(0.8, 0.8, 0.8))
			_right_click(ev.position)
	elif ev is InputEventMouseMotion:
		if mouse_down and ev.position.distance_to(drag_start) > 8.0:
			dragging = true
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)


func _key(ev) -> void:
	# fix: quit game. Ctrl+Q always works, even while a panel is open.
	if ev.keycode == KEY_Q and ev.ctrl_pressed:
		_request_quit()
		return
	# Job change #203: Ctrl+T opens or closes the TEST card; Esc closes it first.
	if ev.keycode == KEY_T and ev.ctrl_pressed:
		toggle_test_card()
		return
	if ev.keycode == KEY_ESCAPE and test_card != null and test_card.is_open():
		test_card.hide_card()
		return
	# Job change #97 part 2b: a rebound key acts as its action's default key (0 = no action).
	var k: int = preload("res://scripts/keymap.gd").translate(ev.keycode)
	# Runaway-panel fix: Space (pause) and M (mission page) never fire while a mouse button or a panel drag is held.
	if (k == KEY_SPACE or k == KEY_M) and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or hud.panel_layout.busy()):
		return
	# Job change #97 part 2c: the Controls panel takes keys for its rebind cursor. Esc or F1 closes it.
	if hud.controls_open:
		if preload("res://scripts/keymap.gd").panel_key(ev.keycode):
			hud.show_controls()
		else:
			hud.close_controls()
		return
	# Job change #97: while the pause menu is open only Esc (close) works; other keys wait.
	if pause_menu != null and pause_menu.is_open():
		if k == KEY_ESCAPE:
			_close_menu(true)
		return
	if ev.alt_pressed and ev.keycode == KEY_O:   # Tim 2026-12-24: show / hide the objective
		hud.toggle_objective()
		return
	if ev.alt_pressed and ev.keycode == KEY_H:   # Tim 2026-12-24: every heavy unit, for a rally or a flank
		select_heavies()
		return
	if ev.alt_pressed and ev.keycode == KEY_N:
		toggle_names()
		return
	if ev.alt_pressed and ev.keycode == KEY_M:   # Tim 2026-12-24: bigger / smaller mini map
		hud.toggle_map_size()
		return
	# Tim 2026-12-24: Alt+key runs the commands on the selected building's panel.
	if ev.alt_pressed and hud.bld_panel.hotkey(ev.keycode, ev.shift_pressed):
		return
	if ev.alt_pressed and hud.commander_panel.hotkey(ev.keycode):
		return
	# Job change #79 part 3c: while the playtest panel is open, Up/Down/1/2 act on its focused item.
	if hud.playtest_panel != null and not ev.ctrl_pressed and not ev.shift_pressed and (k == KEY_UP or k == KEY_DOWN or k == KEY_1 or k == KEY_2):
		hud.playtest_key(playtest_list(), k)
		return
	if mode == "" and ev.pressed and not ev.echo and ev.keycode >= KEY_KP_1 and ev.keycode <= KEY_KP_3 and not unit_spots.is_empty():
		_send_to_unit_spot(ev.keycode - KEY_KP_1)
		return
	if mode == "place" and ev.keycode >= KEY_KP_1 and ev.keycode <= KEY_KP_3 and not spot_list.is_empty():
		# Job change #112 step 2: numpad 1-3 places at suggestion 1-3 (1-9 are control groups)
		if ev.keycode - KEY_KP_1 < spot_list.size():
			place_c0 = spot_list[ev.keycode - KEY_KP_1]["c0"]
			place_ok = _valid_place(place_kind, place_c0)
			_try_place()
		return
	if k == KEY_ESCAPE:
		if mode == "" and G.staff[G.PLAYER].autopilot:
			G.staff[G.PLAYER].set_autopilot(false)
		elif mode != "":
			_cancel_mode()
		elif hud.any_side_page_open():
			hud.close_side_pages()   # Job change #102 step 5: close the page first, the menu next Esc
		else:
			_open_menu()
	elif k == KEY_X and mode == "":
		# Job change #71: X clears the queued waypoints of the selected units (the current leg keeps going).
		var with_queue := _sel_units().filter(func(u): return not u.waypoints.is_empty())
		if not with_queue.is_empty():
			G.issue(G.PLAYER, {"type": "clear_waypoints", "units": with_queue})
			hud.message("Waypoints cleared.", Color(0.8, 0.9, 1.0))
	elif k == KEY_F:
		if not _sel_units().is_empty():
			_cancel_mode()
			mode = "amove"
	elif k == KEY_SEMICOLON:
		for line in G.SquadView.roll_call_selection(selected):
			hud.message(line, Color(0.85, 0.92, 1.0), "report")
	elif k == KEY_I:
		info_on = not info_on
		if not info_on:
			hud.show_info("", Vector2.ZERO)
	elif k == KEY_M:
		hud.toggle_level_panel()
	elif k == KEY_F5:
		_quicksave("quick")
	elif k == KEY_F8:
		_quickload(preload("res://scripts/savegame.gd").slot("quick"))
	elif k == KEY_F9:
		var muted: bool = G.sfx.toggle_mute()
		hud.message("Sound " + ("muted (F9)" if muted else "on (F9)"), Color(0.8, 0.85, 0.9))
	elif k == KEY_X:
		G.issue(G.PLAYER, {"type": "stop", "units": _sel_units()})
	elif k == KEY_H:
		var hq = G.nearest_building(G.PLAYER, "hq", cam.position)
		if hq != null:
			CamNav.remember(cam.position)
			cam.position = hq.position
	elif k == KEY_G:
		var sel := _sel_units()
		for u in sel:
			u.hold_ground = not u.hold_ground
		if not sel.is_empty():
			G.hud.message("Hold ground %s" % ("on" if sel[0].hold_ground else "off"), Color(0.8, 0.9, 1.0))
	elif k == KEY_K:
		if not _sel_units().is_empty():
			_cancel_mode()
			mode = "squad_attack"
			G.hud.message("Squad attack: click a point (Shift = several).", Color(1.0, 0.8, 0.5))
	elif k == KEY_E:
		var mname: String = G.Hunters.cycle_mission(_sel_units())
		if mname != "":
			G.hud.message("Hunter mission: %s" % ("auto (sensors, medics, artillery, harvesters)" if mname == "auto" else mname), Color(1.0, 0.7, 0.4))
	elif k == KEY_V:
		# Change #13: deploy / undeploy the selected sensors (deployed = sees farther, cannot move).
		for u in _sel_units():
			if u.kind == "sensor":
				u.set_deployed(not u.deployed)
				G.hud.message("%s %s" % [u.stats["name"], "deployed: sees farther, stays put" if u.deployed else "packed up"], Color(0.6, 0.9, 1.0))
	elif k == KEY_D:
		if not _sel_units().is_empty():
			_cancel_mode()
			mode = "squad_defend"
			G.hud.message("Defend: click one of your buildings.", Color(0.6, 0.9, 1.0))
	elif k == KEY_J:
		_hold_selected_squads()
	elif k == KEY_BRACERIGHT:   # Job change #187b: how the next orders-list post ends
		orders_next_end()
	elif k == KEY_BRACELEFT:   # Job change #187: orders list ({ arms the next kind, Shift+{ clears the list)
		_orders_key()
	elif k == KEY_R:
		_cycle_roles()
	elif k == KEY_L:
		# Change #49: lay a road. Click the start, then the end.
		_cancel_mode()
		mode = "road_a"
		G.hud.message("Build road: click the start, then the end (%d credits per cell)" % G.RoadBuild.CELL_COST, Color(0.8, 0.7, 0.5))
	elif k == KEY_Z:
		# Change #43: plant a hidden IED on the ground you click next.
		_cancel_mode()
		mode = "ied"
		G.hud.message("Plant IED: click open ground (%d credits, %d max active)" % [G.IED_COST, G.IED_MAX], Color(1.0, 0.7, 0.4))
	elif k == KEY_BRACKETLEFT:   # Job change #135 (b): skip to the action
		_toggle_skip()
	elif k == KEY_BRACKETRIGHT:   # Job change #84: repeat production for the selected producer
		var from := "barracks" if G.queues[G.PLAYER]["barracks"].size() > 0 or G.queues[G.PLAYER]["factory"].is_empty() else "factory"
		for e in selected:
			if e.is_building and e.team == G.PLAYER and e.kind in ["barracks", "factory"]:
				from = e.kind
				break
		G.hud.message(G.toggle_repeat(G.PLAYER, from), Color(0.7, 0.9, 1.0))
	elif k == KEY_A and ev.ctrl_pressed:
		_select_army()
	elif k == KEY_A and G.Features.on("guard"):   # Job change #83: guard a friendly unit or building
		_start_guard_mode()
	elif k == KEY_COMMA and G.Features.on("patrol"):   # Job change #82: patrol route (P is staff priority)
		if mode == "patrol":
			patrol_loop = not patrol_loop
			hud.message("Patrol: %s" % ("loop" if patrol_loop else "back and forth"), Color(0.6, 1.0, 0.8))
		else:
			_start_patrol_mode()
	elif k == KEY_O:
		var st = G.staff[G.PLAYER]
		st.set_autopilot(not st.autopilot)
	elif k == KEY_ENTER or k == KEY_KP_ENTER:
		_take_or_return_squads()
	elif k == KEY_U:   # not Q: the camera rotates while Q is held
		G.staff[G.PLAYER].toggle_quartermaster()
	elif k == KEY_P:
		G.staff[G.PLAYER].cycle_priority()
	elif k == KEY_B:
		G.staff[G.PLAYER].cycle_risk()
	elif k == KEY_Y:
		G.staff[G.PLAYER].approve()
	elif k == KEY_N:
		G.staff[G.PLAYER].reject()
	elif k == KEY_SPACE:
		_toggle_pause()
	elif k == KEY_TAB:
		if not selected.is_empty():
			CamNav.remember(cam.position)
			cam.position = selected[0].position
	elif k == KEY_QUOTELEFT:   # Job change #179: back to where the camera was before the last jump
		if not CamNav.go_back(cam):
			hud.message("No earlier camera spot.")
	elif k == KEY_PAGEDOWN or k == KEY_PAGEUP:   # #179: cycle through the squads
		var sq = CamNav.cycle_squad(G.squads[G.PLAYER], 1 if k == KEY_PAGEDOWN else -1)
		if sq == null:
			hud.message("No squads.")
		else:
			_clear_sel()
			for u in sq.living():
				_add_sel(u)
			CamNav.remember(cam.position)
			cam.position = CamNav.centre_of(sq.living())
			hud.message("Squad %s selected" % sq.name)
	elif k == KEY_F3:
		# Follow the selection (Tim 2026-12-03): the camera glides after whatever is selected.
		cam.follow_on = not cam.follow_on
		G.hud.message("Follow selection %s" % ("on (WASD or middle-drag stops it)" if cam.follow_on else "off"), Color(0.7, 0.9, 1.0))
	elif k == KEY_T:
		_set_speed(0.25 if G.sim_speed == 1.0 else 1.0)
	elif k == KEY_MINUS:
		_step_speed(-1)
	elif k == KEY_EQUAL:
		_step_speed(1)
	elif k == KEY_BACKSLASH:
		# Job change #90 slice 3b: treatment policy of your team (poor / fair / good).
		var pol: String = G.Prisoners.cycle_policy(G.PLAYER)
		G.hud.message(G.Prisoners.policy_note(pol), Color(0.9, 0.85, 0.6))
	elif k == KEY_APOSTROPHE:
		# Job change #91: pick the reply to a claim about prisoner treatment (sent when the timer ends).
		var ch: String = G.Allegations.cycle_choice(G.PLAYER)
		G.hud.message(G.Allegations.choice_note(ch) if ch != "" else "No claim about prisoners is waiting for a reply.", Color(0.9, 0.85, 0.6))
	elif k == KEY_F7:
		G.Truce.break_by(G.PLAYER)
	elif k == KEY_F1:
		hud.toggle_help()
	elif k == KEY_F2:
		hud.toggle_objective()
	elif k == KEY_F4:
		hud.toggle_features_panel()
	elif k == KEY_F6:   # Job change #75: away mode (Backspace is taken by #74 undo)
		G.staff[G.PLAYER].toggle_away()   # the return summary goes to the message log
	elif k == KEY_F12:   # Job change #76: alerts calm list / quiet / old pop-ups
		hud.cycle_digest_mode()
	elif k == KEY_F10:   # Job change #79: playtest checklist (F9 is sound mute)
		hud.toggle_playtest_panel(playtest_list())
	elif k == KEY_PERIOD:   # Job change #74: select the idle units and centre the camera on them
		var idle_list: Array = idle_watch.find_idle()
		if idle_list.is_empty():
			hud.message("No idle units.")
		else:
			selected = idle_list
			var c := Vector3.ZERO
			for u in idle_list:
				c += u.position
			CamNav.remember(cam.position)
			cam.position = c / idle_list.size()
	elif k == KEY_BACKSPACE:   # Job change #74: give back the last auto-assign
		hud.message(idle_watch.undo(groups))
	elif k == KEY_C:
		group_flags = not group_flags
		hud.message("Group flags %s" % ("on" if group_flags else "off"))
	elif k >= KEY_1 and k <= KEY_3 and not G.ChoicePoints.open_point.is_empty() and not ev.ctrl_pressed and not ev.shift_pressed:
		G.ChoicePoints.choose(k - KEY_1)   # #92b: answer the open decision
	elif k >= KEY_0 and k <= KEY_9 and G.Features.on("officer_keys"):   # Tim 2026-12-26: numbers pick officers
		if ev.ctrl_pressed or ev.shift_pressed:
			hud.message("The number keys pick your officers. Groups of your own: switch \"Number keys pick officers\" off (F4).", Color(1.0, 0.8, 0.5))
		else:
			_pick_officer(9 if k == KEY_0 else k - KEY_1)
	elif k >= KEY_1 and k <= KEY_9:
		var n := k - KEY_1 + 1
		if ev.ctrl_pressed or ev.shift_pressed:   # Ctrl: replace the group, Shift: add to it
			hud.message(GroupTools.assign(groups, n, _sel_units(), ev.shift_pressed and not ev.ctrl_pressed))
		elif groups.has(n):
			_clear_sel()
			for u in groups[n]:
				if is_instance_valid(u) and u.alive:
					_add_sel(u)
			if CamNav.tap(n, Time.get_ticks_msec()):   # #179: double-tap centres the camera on the group
				var gc := CamNav.centre_of(groups[n])
				if gc != Vector3.INF:
					CamNav.remember(cam.position)
					cam.position = Vector3(gc.x, cam.position.y, gc.z)


# ---------------------------------------------------------------- selection and orders

## Officer number `i` (0 = the first) and his squad; the second tap goes to him.
func _pick_officer(i: int) -> void:
	var list: Array = G.squads[G.PLAYER]
	if i >= list.size() or list[i].living().is_empty():
		hud.message("You have no officer %d now." % (i + 1), Color(1.0, 0.8, 0.5))
		return
	if CamNav.tap(i + 1, Time.get_ticks_msec()):
		CamNav.remember(cam.position)
		hud.commander_panel._look(list[i])
	else:
		hud.commander_panel._look_select(list[i])


func _clear_sel() -> void:
	for e in selected:
		if is_instance_valid(e):
			e.set_selected(false)
	selected.clear()


func _add_sel(e) -> void:
	if selected.has(e):
		return
	selected.append(e)
	e.set_selected(true)


func _sel_units() -> Array:
	return selected.filter(func(e): return is_instance_valid(e) and e.alive and not e.is_building)


func _sel_building():
	for e in selected:
		if is_instance_valid(e) and e.is_building:
			return e
	return null


func _click_select(sp: Vector2, add: bool, dbl: bool) -> void:
	var e = pick(sp)
	if e == null or e.team != G.PLAYER:
		if not add:
			_clear_sel()
		return
	if dbl and e.is_building:   # Job change #68: double-click a building = select all your buildings of that kind
		_clear_sel()
		for b in G.buildings:
			if b.team == G.PLAYER and b.kind == e.kind and b.alive:
				_add_sel(b)
		return
	if dbl and not e.is_building:
		_clear_sel()
		var vr := get_viewport().get_visible_rect()
		for u in G.units:
			if u.team == G.PLAYER and u.kind == e.kind and not cam.cam.is_position_behind(u.position):
				if vr.has_point(cam.cam.unproject_position(G.lifted(u.position))):
					_add_sel(u)
		return
	if e.is_building or not add or _sel_building() != null:
		_clear_sel()
	elif selected.has(e):
		e.set_selected(false)
		selected.erase(e)
		return
	_add_sel(e)
	# Job change #180: a click on a soldier selects its whole squad (Alt+click or the F4 switch: one unit).
	if click_selects_squad() and not e.is_building and e.squad != null:
		for m in e.squad.living():
			if m != e and not selected.has(m):
				_add_sel(m)


## Job change #180: true when a plain click selects the whole squad (F4 "click_squad", default on; Alt = single unit).
func click_selects_squad() -> bool:
	return G.Features.on("click_squad") and not Input.is_key_pressed(KEY_ALT)


func _box_select(r: Rect2, add: bool) -> void:
	if not add or _sel_building() != null:
		_clear_sel()
	var boxed: Array = []
	for u in G.units:
		if u.team != G.PLAYER or cam.cam.is_position_behind(u.position):
			continue
		if r.has_point(cam.cam.unproject_position(G.lifted(u.position + Vector3(0, 0.8, 0)))):
			boxed.append(u)
	for u in box_picks(boxed):
		_add_sel(u)


## Tim 2026-12-25: Ctrl+A, every fighter on the map, officers on post included, for a major push.
func _select_army() -> void:
	_cancel_mode()
	_clear_sel()
	for u in box_picks(G.units_of(G.PLAYER).filter(func(e): return e.alive)):
		_add_sel(u)
	G.hud.message("Whole army selected (%d)." % selected.size(), Color(0.6, 0.9, 1.0))


## Tim 2026-12-24: a box over an army takes the fighters only, so harvesters and scouts stay at their work instead of
## going to get shot. A box with nothing but those still picks them, and Shift+click adds one on purpose.
func box_picks(boxed: Array) -> Array:
	var army: Array = boxed.filter(func(u): return u.kind not in ["harvester", "collector", "scout", "airscout"])
	return army if not army.is_empty() else boxed


## Job change #68: sets the selected barracks/factory rally point (right-click ground and the building panel use it).
func set_rally_at(gp: Vector3) -> void:
	var b = _sel_building()
	if b != null and (b.kind == "barracks" or b.kind == "factory"):
		b.rally = gp
		b.rally_custom = true
		G.fx.marker(gp, Color(0.4, 1.0, 0.5))


func _orders_key() -> void:
	var units := _sel_units()
	if Input.is_key_pressed(KEY_SHIFT):
		G.issue(G.PLAYER, {"type": "orders", "units": units, "mode": "clear"})
		orders_arm = ""
		orders_first = null
		hud.message("Orders list cleared.", Color(0.75, 0.9, 1.0))
		return
	orders_next_kind()


func orders_next_kind() -> void:
	orders_first = null
	orders_arm = ORDERS_ARM[(ORDERS_ARM.find(orders_arm) + 1) % ORDERS_ARM.size()]
	if orders_arm == "":
		hud.message("Orders list: off. Right-click moves again.", Color(0.75, 0.9, 1.0))
	else:
		var how := {"guard": "click a friendly unit or building", "patrol": "click two points", "retreat": "click anywhere (the unit goes to the HQ)"}
		hud.message("Orders list: %s - %s (Alt = top of the list). { for the next kind." % [G.OrdersList.LABELS[orders_arm], how.get(orders_arm, "right-click adds the post")], Color(0.75, 0.9, 1.0))


## } cycles how the NEXT post ends (never, timer, until clear, until hurt).
func orders_next_end() -> void:
	orders_end = ORDERS_END[(ORDERS_END.find(orders_end) + 1) % ORDERS_END.size()]
	hud.message("Orders list: the next post ends %s." % ORDERS_END_HINT[orders_end], Color(0.75, 0.9, 1.0))


func _orders_click(units: Array, gp: Vector3, sp := Vector2.ZERO) -> void:
	var opts := {}
	var at := gp
	if orders_arm in ["hold", "defend", "wait", "guard", "patrol"]:
		match orders_end:
			"timer":
				opts = {"s": 20.0}
			"clear":
				opts = {"end": "clear"}
			"hp":
				opts = {"end": "hp", "hp": 0.5}
		if orders_arm == "wait" and orders_end == "":
			opts = {"s": 20.0}
	if orders_arm == "guard":
		var f = pick(sp)
		if f == null or f.team != G.PLAYER or units.has(f):
			hud.message("Guard: click a friendly unit, harvester or building.", Color(1.0, 0.7, 0.4))
			return
		opts["t"] = f
		at = f.position
	elif orders_arm == "patrol":
		if orders_first == null:
			orders_first = gp
			G.fx.marker(gp, Color(0.75, 0.9, 1.0))
			hud.message("Patrol: now click the second point.", Color(0.75, 0.9, 1.0))
			return
		at = orders_first
		opts["p2"] = gp
		orders_first = null
	add_order_post(units, G.OrdersList.entry(orders_arm, at, opts), Input.is_key_pressed(KEY_ALT) or orders_top)
	G.fx.marker(gp, Color(0.75, 0.9, 1.0))


## One entry onto the selection's list through the command path (the card, the keys and tests use this).
func add_order_post(units: Array, e: Dictionary, top := false) -> void:
	G.issue(G.PLAYER, {"type": "orders", "units": units, "mode": "insert" if top else "append", "entries": [e]})


func _right_click(sp: Vector2) -> void:
	var units := _sel_units()
	var gp := ground_at(sp)
	if orders_arm != "" and not units.is_empty():
		_orders_click(units, gp, sp)
		return
	if units.is_empty():
		set_rally_at(gp)
		return
	var e = pick(sp)
	if e != null and e.team != G.PLAYER:
		G.issue(G.PLAYER, {"type": "attack", "units": units, "target": e})
		G.fx.marker(e.position, Color(1.0, 0.3, 0.25))
		return
	# Job change #23: right-click on a plateau's cliff ring with siege units selected = level the ridge.
	var ridge = _ridge_at(gp)
	var sieges: Array = units.filter(func(u): return G.UNITS[u.kind].get("siege", false))
	if ridge != null and not sieges.is_empty():
		G.issue(G.PLAYER, {"type": "level", "units": sieges, "plan": ridge})
		G.fx.marker(G.cell_center(ridge["hill"]), Color(1.0, 0.7, 0.2))
		hud.message("Shelling the ridge: it needs about %d s of fire from several tanks or mortars." % int(G.Levelling.LEVEL_SECONDS), Color(1.0, 0.8, 0.4))
		units = units.filter(func(u): return not sieges.has(u))
		if units.is_empty():
			return
	var cr = _crystal_at(gp)
	var movers: Array = []
	for u in units:
		if u.kind == "harvester" and e != null and e.is_building and e.kind == "refinery":
			G.issue(G.PLAYER, {"type": "return", "units": [u], "target": e})
		elif u.armor == "vehicle" and e != null and e.is_building and e.kind == "factory" and e.team == G.PLAYER:
			# Drive over to the War Factory to get patched up.
			G.issue(G.PLAYER, {"type": "move", "units": [u], "pos": e.exit_point() + Vector3(G.grng.randf_range(-4.0, 4.0), 0.0, G.grng.randf_range(0.0, 3.0))})
		elif u.kind == "harvester" and cr != null:
			G.issue(G.PLAYER, {"type": "harvest", "units": [u], "target": cr})
		else:
			movers.append(u)
	if not movers.is_empty():
		# Job change #70: a destination with no ground route still gets the move (units stop at the
		# nearest reachable point), but the player is told and sees a red marker, not a silent no-op.
		var reachable := G.has_route(movers[0].position, gp)
		last_order_note = "ok" if reachable else "unreachable"
		if not reachable:
			hud.message("Can't reach that spot: moving to the nearest reachable point", Color(1.0, 0.6, 0.4))
		# Job change #71: a one-time tip so players find the waypoint queue.
		if not _wp_hint_shown and not _shift_held():
			_wp_hint_shown = true
			hud.message("Tip: Shift + right-click adds a waypoint. X clears the queue.", Color(0.6, 0.85, 1.0))
		G.issue(G.PLAYER, {"type": "move", "units": movers, "pos": gp, "append": _shift_held()})
		G.fx.marker(gp, Color(0.4, 1.0, 0.5) if reachable else Color(1.0, 0.25, 0.2))
		return
	G.fx.marker(gp, Color(0.4, 1.0, 0.5))


## Job change #23: the levelable plateau whose cliff ring is at a ground point, or null.
func _ridge_at(gp: Vector3):
	for p in G.hills:
		var d := gp.distance_to(G.cell_center(p["hill"])) / G.CELL
		if d > Hills.RADIUS and d <= Hills.RING + 1.0 and G.Levelling.allowed(p) and G.Levelling.stage(p) < 3:
			return p
	return null


## Job change #70: Shift counts as held only if there was recent input. A stuck Shift
## (missed key-up) must not turn every click into a queued waypoint.
func _shift_held() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) and Time.get_ticks_msec() - _last_input_ms < 10000


## Job change #70: a visible banner while a click-mode is active.
func mode_banner() -> String:
	if mode == "":
		return ""
	var t: String = MODE_BANNERS.get(mode, "MODE: " + mode)
	if _shift_held():
		t += "  [Shift: queue]"
	return "[ %s ]   " % t


## Commander panel: the next map click says where this squad goes to stay.
func start_post(q) -> void:
	_cancel_mode()
	post_squad = q
	mode = "post"
	hud.message("Send squad: click a spot, or one of your buildings to garrison it. Esc cancels.", Color(0.6, 0.9, 1.0))


## One of our buildings = garrison it; anything else = hold that spot.
func post_click(ge, p: Vector3) -> void:
	mode = ""
	var q = post_squad
	if q == null or q.living().is_empty() or q.leader == null:
		return
	var cmd := {"type": "squad_hold", "units": [q.leader], "pos": p}
	var where := "that spot"
	if ge != null and ge.team == G.PLAYER and ge.is_building:
		cmd["target"] = ge
		cmd["pos"] = ge.position
		where = "the " + _entity_name(ge)
	G.issue(G.PLAYER, cmd)
	G.fx.marker(cmd["pos"], Color(0.6, 0.9, 1.0))
	hud.message("%s: going to hold %s." % [q.officer if q.officer != "" else q.name, where], Color(0.6, 0.9, 1.0))


## All our armed vehicles (not harvesters). Right-click moves them, F attack-moves; they leave their squads for it
## unless the squad's leader is one of them.
func select_heavies() -> void:
	var list: Array = G.units_of(G.PLAYER).filter(func(u): return is_instance_valid(u) and u.alive \
			and u.armor == "vehicle" and u.weapon != "" and u.kind != "harvester")
	if list.is_empty():
		hud.message("No heavy units yet: build them at the War Factory.", Color(1.0, 0.7, 0.4))
		return
	_cancel_mode()
	_clear_sel()
	for u in list:
		_add_sel(u)
	hud.message("%d heavy units selected: right-click to move, F to attack-move." % list.size(), Color(0.6, 0.9, 1.0))


func toggle_names() -> void:
	var L = preload("res://scripts/labels.gd")
	L.names_on = not L.names_on
	for u in G.units_of(G.PLAYER):
		if is_instance_valid(u) and u.alive:
			u._update_lead_mark()
	hud.message("Names on (Alt+N)" if L.names_on else "Names off (Alt+N)", Color(0.8, 0.85, 0.9))


func order_move_to(p: Vector3) -> void:
	var units := _sel_units()
	if not units.is_empty():
		G.issue(G.PLAYER, {"type": "move", "units": units, "pos": p})


## STATUS card line: what the player has right now (alive units only; buildings and queued units are not counted).
func forces_text() -> String:
	var troops := 0
	var vehicles := 0
	var harv := 0
	var foot_kinds := {}   # Tim 2026-12-24: what the troops and vehicles are made of
	var veh_kinds := {}
	for u in G.units:
		if not is_instance_valid(u) or not u.alive or u.team != G.PLAYER:
			continue
		if u.kind == "harvester":
			harv += 1
		elif u.armor == "vehicle":
			vehicles += 1
			veh_kinds[u.kind] = veh_kinds.get(u.kind, 0) + 1
		else:
			troops += 1
			foot_kinds[u.kind] = foot_kinds.get(u.kind, 0) + 1
	var sq := 0
	for q in G.squads[G.PLAYER]:
		if q.living().size() > 0:
			sq += 1
	# parts are split by three spaces; the status card puts each on its own line
	var s := "Troops %d%s   Vehicles %d%s   Harvesters %d" % [troops, _kind_lines(foot_kinds), vehicles, _kind_lines(veh_kinds), harv]
	if sq > 0:
		s += "   Squads %d" % sq
	return s


## One indented line per unit kind, in the usual build order, with names short enough for the narrow card.
func _kind_lines(counts: Dictionary) -> String:
	var kinds: Array = G.UNIT_ORDER.filter(func(k): return counts.has(k))
	for k in counts:
		if not kinds.has(k):
			kinds.append(k)
	var out := ""
	for k in kinds:
		var nm: String = String(G.UNITS[k]["name"]).replace(" Trooper", "").replace("Battle ", "")
		out += "\n  %s %d" % [nm, counts[k]]
	return out


## What a unit is doing, in plain words (selection panel).
func order_words(e) -> String:
	if e.guard_of != null and is_instance_valid(e.guard_of):
		var tn: String = e.guard_of.stats["name"] if "stats" in e.guard_of else "a unit"
		return "Guarding the %s%s" % [tn, " (sent by the game)" if e.auto_guard else ""]
	match e.order:
		"move":
			return "Moving"
		"amove":
			return "Attack-moving"
		"attack":
			return "Attacking"
		"harvest":
			return "Harvesting"
		"react":
			return "Fighting back"
	return "Idle"


func selection_text() -> String:
	return mode_banner() + _selection_base_text()


func _selection_base_text() -> String:
	selected = selected.filter(func(e): return is_instance_valid(e) and e.alive)
	if selected.is_empty():
		return "Drag to select units.  Right-click to move or attack.  F1 = help"
	if selected.size() == 1:
		var e = selected[0]
		var s := "%s   HP %d / %d" % [e.stats["name"], int(e.hp), int(e.max_hp)]
		if e.is_building:
			if e.constructing:
				s += "   (building %d%%)" % int(e.built * 100.0)
			elif e.kind == "barracks" or e.kind == "factory":
				s += "   Right-click the ground to set a rally point"
		elif e.kind == "harvester":
			s += "   Cargo %d / 500" % int(e.cargo)
		if not e.is_building and e.armor == "vehicle" and e.hp < e.max_hp * 0.7:
			s += "   Damaged: right-click your War Factory to repair"
		var rl: String = G.Rank.line(e)
		if rl != "":
			s += "\n" + rl
		var hgl: String = G.HighView.unit_line(e)
		if hgl != "":
			s += "\n" + hgl
		if not e.is_building:
			s += "\nOrder: " + order_words(e)
			if e.squad != null:
				s += "\n%s (%d men: %s), officer %s%s" % [G.SquadView.squad_word(e.squad), e.squad.living().size(), G.SquadView.make_up(e.squad),
						e.squad.officer, " (this unit)" if e.squad.leader == e else ""]
				if G.Company.kind_of(e.squad.living()) == "mixed":
					s += "\n" + G.SquadView.company_line(e.squad)
			elif e.team == G.PLAYER and e.kind != "harvester":
				s += "\nNot in a squad"
		return s
	var counts := {}
	for e in selected:
		var nm: String = e.stats["name"]
		counts[nm] = counts.get(nm, 0) + 1
	var parts := PackedStringArray()
	for k in counts:
		parts.append("%d %s" % [counts[k], k])
	var text := ",  ".join(parts)
	var sq0 = selected[0].squad if not selected[0].is_building else null
	if sq0 != null and selected.all(func(e): return not e.is_building and e.squad == sq0):
		text += "\nSquad %s (%d men), officer %s" % [sq0.name, sq0.living().size(), sq0.officer]
	else:
		var sl: String = G.SquadView.squads_of(selected)
		if sl != "":
			text += "\n" + sl
	return text


# ---------------------------------------------------------------- building placement

func start_place(kind: String) -> void:
	if G.game_over:
		return
	if not G.can_build(G.PLAYER, kind):
		if kind == "bunker" and not G.bunker_free(G.PLAYER):
			hud.message("Bunker: already built this phase", Color(1.0, 0.6, 0.4))
			return
		var req: String = G.BUILDINGS[kind]["req"]
		hud.message("Requires %s" % (G.BUILDINGS[req]["name"] if req != "" else "Command Center"), Color(1.0, 0.6, 0.4))
		return
	if G.money[0] < int(G.BUILDINGS[kind]["cost"]):
		hud.message("Not enough credits", Color(1.0, 0.6, 0.4))
		return
	_cancel_mode()
	mode = "place"
	place_kind = kind
	_spot_t = 0.0
	spot_list = []
	var s: Vector2i = G.BUILDINGS[kind]["size"]
	var bm := BoxMesh.new()
	bm.size = Vector3(s.x * G.CELL, 1.5, s.y * G.CELL)
	ghost_mat = StandardMaterial3D.new()
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost = MeshInstance3D.new()
	ghost.mesh = bm
	ghost.material_override = ghost_mat
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)


func _road_click(p: Vector3) -> void:
	if mode == "road_a":
		_road_from = p
		mode = "road_b"
		return
	mode = ""
	var r: Dictionary = G.RoadBuild.order(G.PLAYER, _road_from, p)
	if r["ok"]:
		G.hud.message("Road ordered: %d cells, about %d credits" % [r["cells"], r["cost"]], Color(0.8, 0.7, 0.5))
	else:
		G.hud.message("Cannot build road: %s" % r["reason"], Color(1.0, 0.5, 0.5))


func _plant_ied_at(p: Vector3) -> void:
	if G.place_ied(G.PLAYER, p):
		G.hud.message("IED planted (only you can see it)", Color(1.0, 0.7, 0.4))
	else:
		G.hud.message("Cannot plant: needs a barracks, %d credits and a free slot" % G.IED_COST, Color(1.0, 0.5, 0.5))


## Job change #82: patrol mode. Click the route points, then right-click to start the patrol.
func _start_patrol_mode() -> void:
	if _sel_units().filter(func(u): return u.can_patrol()).is_empty():
		hud.message("Patrol: select combat units (harvesters and scouts do not patrol).", Color(1.0, 0.6, 0.4))
		return
	_cancel_mode()
	mode = "patrol"
	patrol_pts = []
	hud.message("Patrol: click 2 or more points, right-click to start. Comma toggles loop / back and forth.", Color(0.6, 1.0, 0.8))


func _finish_patrol() -> void:
	var units: Array = _sel_units().filter(func(u): return u.can_patrol())
	mode = ""
	if units.is_empty() or patrol_pts.size() < 2:
		hud.message("Patrol cancelled: it needs 2 points and combat units.", Color(0.8, 0.8, 0.8))
		return
	# Points with no ground route are dropped with a note; the rest of the route is kept.
	var pts: Array = []
	var prev: Vector3 = units[0].position
	for p in patrol_pts:
		if G.has_route(prev, p):
			pts.append(p)
			prev = p
		else:
			hud.message("Patrol: a point cannot be reached and was skipped", Color(1.0, 0.6, 0.4))
	patrol_pts = []
	if pts.size() < 2:
		hud.message("Patrol cancelled: fewer than 2 reachable points.", Color(0.8, 0.8, 0.8))
		return
	G.issue(G.PLAYER, {"type": "patrol", "units": units, "points": pts, "loop": patrol_loop})
	hud.message("Patrol set: %d units, %d points, %s" % [units.size(), pts.size(), "loop" if patrol_loop else "back and forth"], Color(0.6, 1.0, 0.8))


## Job change #112 step 2: recompute the suggested spots for the building being placed (defenses only).
func refresh_spots() -> void:
	spot_list = []
	if mode != "place" or not G.Features.on("spot_hints") or not (place_kind in preload("res://scripts/spots.gd").DEFENSE_KINDS):
		return
	var kind := place_kind
	spot_list = preload("res://scripts/spots.gd").suggest(kind, G.PLAYER, func(c0: Vector2i) -> bool: return _valid_place(kind, c0))


## A click within ~40 px of a suggestion marker snaps the placement to it.
func _spot_pick_at(screen: Vector2) -> void:
	var best := 40.0
	for sp in spot_list:
		var wp: Vector3 = G.lifted(sp["pos"])
		if cam.cam.is_position_behind(wp):
			continue
		var d: float = cam.cam.unproject_position(wp).distance_to(screen)
		if d < best:
			best = d
			place_c0 = sp["c0"]
			place_ok = _valid_place(place_kind, place_c0)


## Job change #112 step 3: ranked stations for the selected tanks / mortars (shown as markers, never moves by itself).
func refresh_unit_spots() -> void:
	unit_spots = []
	if not G.Features.on("spot_hints"):
		return
	var Spots = preload("res://scripts/spots.gd")
	var role: String = Spots.role_of(_sel_units())
	if role != "":
		unit_spots = Spots.suggest_units(role, G.PLAYER)


func _unit_spot_at(screen: Vector2) -> int:
	var best := 28.0
	var idx := -1
	for i in unit_spots.size():
		var wp: Vector3 = G.lifted(unit_spots[i]["pos"])
		if cam.cam.is_position_behind(wp):
			continue
		var d: float = cam.cam.unproject_position(wp).distance_to(screen)
		if d < best:
			best = d
			idx = i
	return idx


func _send_to_unit_spot(i: int) -> void:
	if i < 0 or i >= unit_spots.size():
		return
	var units := _sel_units()
	if units.is_empty():
		return
	G.issue(G.PLAYER, {"type": "move", "units": units, "pos": unit_spots[i]["pos"]})
	hud.message("Heavy units sent to suggestion %d: %s" % [i + 1, unit_spots[i]["reason"]], Color(0.6, 1.0, 0.8))


## Job change (Tim 2026-12-02): every click-mode shows a banner, and a failed click says why (the mode stays on).
func _refresh_mode_banner() -> void:
	if mode != _shown_mode:
		mode_reason = ""   # a new mode starts with no failure to show
	if mode == _shown_mode and mode_reason == _shown_reason:
		return
	_shown_mode = mode
	_shown_reason = mode_reason
	var text: String = MODE_BANNER.get(mode, "")
	if text != "" and mode_reason != "":
		text += "\n" + mode_reason
	hud.show_mode_banner(text)
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if mode != "" else Input.CURSOR_ARROW)


## A failed click: keep the mode, show the reason in the banner and as a red line.
func _mode_fail(reason: String) -> void:
	mode_reason = reason
	hud.show_feedback(reason, false)
	hud.message(reason, Color(1.0, 0.6, 0.4))


## A finished action: green line and log entry. The caller ends the mode.
func _mode_ok(text: String) -> void:
	hud.show_feedback(text, true)
	hud.message(text, Color(0.6, 0.9, 1.0))


func _entity_name(e) -> String:
	var st = e.get("stats")
	if st is Dictionary and st.has("name"):
		return str(st["name"])
	return "building" if e.is_building else "unit"


## A pressed: needs selected combat units. Says why when it cannot start.
func _start_guard_mode() -> void:
	if _sel_units().is_empty():
		_mode_fail("Select units first, then press A.")
		return
	if _sel_units().filter(func(u): return u.can_guard()).is_empty():
		_mode_fail("No combat units selected: harvesters and scouts cannot guard.")
		return
	_cancel_mode()
	mode = "guard"
	hud.message("Guard: click a friendly unit or building. Esc cancels.", Color(0.6, 0.9, 1.0))


## Guard click. Returns true when the order was given; otherwise the mode stays open with the reason shown.
func _guard_click(ge) -> bool:
	if ge == null or ge.team != G.PLAYER:
		_mode_fail("Not a friendly unit or building: click one of yours (Esc cancels).")
		return false
	var gunits: Array = _sel_units().filter(func(u): return u.can_guard() and u != ge)
	if gunits.is_empty():
		_mode_fail("No combat unit can guard that: pick another unit, or select combat units first.")
		return false
	# Change modefeedback 2: refuse targets no selected unit can walk to, so the player is told why.
	gunits = gunits.filter(func(u): return G.has_route(u.position, ge.position))
	if gunits.is_empty():
		_mode_fail("Target is too far or unreachable: pick a closer friendly (Esc cancels).")
		return false
	G.issue(G.PLAYER, {"type": "guard", "units": gunits, "target": ge})
	G.fx.marker(ge.position, Color(0.6, 0.9, 1.0))
	for u in gunits:
		G.fx.line_flash(u.position, ge.position, Color(0.6, 0.9, 1.0), 2.0)
	_mode_ok("Guarding %s with %d units" % [_entity_name(ge), gunits.size()])
	mode = ""
	return true


## Sends one wheel-up notch at pos through the viewport and says whether the camera distance changed.
func _wheel_moves_cam(pos: Vector2) -> bool:
	cam.dist = 60.0
	var before: float = cam.dist
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_UP
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev)
	return not is_equal_approx(cam.dist, before)


## Job change #98 (edge scrolling, step 1): pure checks of the camera's edge pan. The cursor in each corner
## pans toward that corner; the centre and points outside the window do not pan; the speed rises toward the
## border; the dwell delay holds the pan back for a moment and resets when the cursor leaves the band.
## Job change #98 step 2: edge scrolling waits while a panel is open, the pause menu is up, a drag is in
## progress or the game is over. Checked every frame by the camera (see rts_camera.gd edge_blocked).
## Job #98b: a button release that lands over a HUD control (or outside the window) can be lost, which left
## mouse_down stuck true and blocked edge scrolling for good. If no button is held, the drag is over.
func _clear_stuck_mouse() -> void:
	if mouse_down and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		mouse_down = false
		dragging = false


func _edge_blocked() -> bool:
	return _edge_block_reason() != ""


## Job change #98c step 1: why edge scrolling is off right now ("" = not blocked). Shown by the debug line.
func _edge_block_reason() -> String:
	if G.game_over:
		return "game over"
	if mouse_down:
		return "mouse drag"
	if pause_menu != null and pause_menu.is_open():
		return "pause menu"
	if hud == null:
		return ""
	if hud.controls_open:
		return "controls open"
	# Job change #102 step 7: a right-panel page is open, so the mouse at the screen edge is for the page, not the map.
	if hud.any_side_page_open():
		return "side page open"
	var names := {"help_panel": "help", "playtest_panel": "playtest", "level_panel": "level panel", "end_panel": "end panel"}
	for k in names:
		var p = hud.get(k)
		if is_instance_valid(p) and p.visible:
			return names[k]
	return ""


func _click_right_at(p: Vector3) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = cam.cam.unproject_position(G.lifted(p))
	_unhandled_input(ev)


## Builds an IED directly (the test base has no barracks, and place_ied needs one).
func _ied_at(p: Vector3):
	var d = G.IedScript.new()
	d.setup(G.PLAYER, p)
	add_child(d)
	G.ieds.append(d)
	return d


## Test helper: every unit leaves its squad and the player's squad list is empty.
func _clear_squads() -> void:
	for u in G.units:
		if u.squad != null:
			u.squad.remove(u)
	G.squads[G.PLAYER] = []


## K key then click: attack-move each selected squad to the point (Job change #35 part 3).
func _attack_selected_squads(p: Vector3) -> void:
	var done := {}
	for u in _sel_units():
		var sq = u.squad
		if sq == null or done.has(sq):
			continue
		done[sq] = true
		sq.attack(p)
		G.hud.message("%s attacking." % sq.name, Color(1.0, 0.7, 0.5))
	if done.is_empty():
		# Units with no squad just get an ordinary attack-move.
		G.issue(G.PLAYER, {"type": "amove", "units": _sel_units(), "pos": p})


## D key: pick one of our buildings; each selected squad defends it (Job change #35 part 4).
func _defend_selected_squads(p: Vector3) -> void:
	var best = null
	var bd := 6.0
	for b in G.buildings:
		if b.team != G.PLAYER or not b.alive:
			continue
		var d: float = b.position.distance_to(p)
		if d < bd:
			bd = d
			best = b
	if best == null:
		G.hud.message("Defend: no building there.", Color(0.8, 0.8, 0.8))
		return
	var done := {}
	for u in _sel_units():
		var sq = u.squad
		if sq == null or done.has(sq):
			continue
		done[sq] = true
		sq.defend(best)
		G.hud.message("%s defending the building." % sq.name, Color(0.6, 0.9, 1.0))


## J key: Hold each selected squad where its members stand now (Job change #35 session B).
## Goes through squad.hold, which goes through G.issue like every other order.
func _update_chip() -> void:
	var taken: Array = []
	for q in G.squads[G.PLAYER]:
		if q.locked and not q.living().is_empty():
			taken.append(q.name)
	var roles: Array = []
	for u in _sel_units():
		if u.squad != null and u.squad.role != "none":
			var t: String = "%s: %s" % [u.squad.name, u.squad.role_name()]
			if not roles.has(t):
				roles.append(t)
	# Campaign levels do not create a staff object, so guard every access.
	var st = G.staff[G.PLAYER]
	var away_on: bool = st != null and st.away.on
	var autopilot_on: bool = st != null and st.autopilot
	if away_on:
		if not st.away.trouble:
			G.hud.set_chip("AWAY MODE - staff in command")
	elif not roles.is_empty():
		G.hud.set_chip("ROLE  " + ", ".join(roles))
	elif not taken.is_empty():
		G.hud.set_chip("DIRECT: " + ", ".join(taken) + ("  (autopilot on)" if autopilot_on else ""))
	elif autopilot_on:
		G.hud.set_chip("AUTOPILOT (Esc = cancel)")
	else:
		G.hud.set_chip("STRATEGIC")


## Enter: take direct control of the selected squads, or hand them back if they are all taken already.
func _take_or_return_squads() -> void:
	var sqs: Array = []
	for u in _sel_units():
		if u.squad != null and not sqs.has(u.squad):
			sqs.append(u.squad)
	if sqs.is_empty():
		G.hud.message("Enter needs selected squad units.", Color(0.8, 0.8, 0.8))
		return
	var all_taken := sqs.all(func(q): return q.locked or q.yours)
	for q in sqs:
		if all_taken:
			q.give_back()
			G.hud.message("%s handed back to the staff." % q.name, Color(0.6, 1.0, 0.7))
		else:
			q.take()
			G.hud.message("YOU: %s under direct control (Enter = hand back)." % q.name, Color(1.0, 0.85, 0.4))


## R key: cycle the role of each selected squad (Job change #41).
func _cycle_roles() -> void:
	var done := {}
	for u in _sel_units():
		var sq = u.squad
		if sq == null or done.has(sq):
			continue
		done[sq] = true
		sq.cycle_role()
		G.hud.message("%s role: %s." % [sq.name, sq.role_name()], Color(0.7, 0.9, 1.0))
	if done.is_empty():
		G.hud.message("R needs selected squad units.", Color(0.8, 0.8, 0.8))


func _hold_selected_squads() -> void:
	var done := {}
	for u in _sel_units():
		var sq = u.squad
		if sq == null or done.has(sq):
			continue
		done[sq] = true
		var list: Array = sq.living()
		if list.is_empty():
			continue
		var c := Vector3.ZERO
		for m in list:
			c += m.position
		sq.hold(c / float(list.size()))
		G.hud.message("%s holding position." % sq.name, Color(0.6, 1.0, 0.7))
	if done.is_empty():
		G.hud.message("Hold needs selected squad units.", Color(0.8, 0.8, 0.8))


func _find_btn(root: Node, prefix: String):
	for c in root.get_children():
		if c is Button and c.text.begins_with(prefix):
			return c
		var f = _find_btn(c, prefix)
		if f != null:
			return f
	return null
