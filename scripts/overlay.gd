extends Control
const GroupTools = preload("res://scripts/group_tools.gd")
## Screen-space drawing: health bars, build progress, harvester cargo, rally lines, drag box, mode hints.

const Labels = preload("res://scripts/labels.gd")
var main
var _tip := ""        # #139: hover tooltip for a map marker, drawn at the end of _draw
var _tip_at := Vector2.ZERO
var _tip_seen := false   # the one-time "what are these rings" message


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if main == null or main.cam == null:
		return
	var cam: Camera3D = main.cam.cam
	_tip = ""
	Labels.begin_frame(main.hud)
	_draw_groups(cam)
	_draw_guard_shields(cam)
	_draw_leader_bubble(cam)
	_draw_squad_view(cam)
	_draw_garrison(cam)
	_draw_squad_attacks(cam)
	_draw_hit_arcs(cam)
	_draw_spot_hints(cam)
	_draw_unit_spots(cam)
	_draw_sensor_cones(cam)
	_draw_height_hint(cam)
	G.CrystalBars.draw(self, cam, main)
	if _tip != "":
		Labels.pill(self, ThemeDB.fallback_font, _tip_at + Vector2(0.0, -34.0), _tip, 15, Color(1, 1, 0.85), Rect2(Vector2.ZERO, size))
	for e in G.units + G.buildings:
		if not is_instance_valid(e) or not e.alive or not e.visible:
			continue
		var show: bool = e.selected or e.hp < e.max_hp or e.constructing
		if not show:
			continue
		var wp: Vector3 = e.position + Vector3(0.0, e.height + 0.8, 0.0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(G.lifted(wp))
		var w := 60.0 if e.is_building else clampf(e.radius * 28.0, 34.0, 52.0)   # Tim 2026-12-24: bigger, readable in a fight
		var frac := clampf(e.hp / e.max_hp, 0.0, 1.0)
		var col := Color(0.3, 0.9, 0.3)
		if frac < 0.3:
			col = Color(0.95, 0.25, 0.2)
		elif frac < 0.6:
			col = Color(0.95, 0.8, 0.2)
		draw_rect(Rect2(sp.x - w * 0.5 - 2.0, sp.y - 2.0, w + 4.0, 11.0), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(sp.x - w * 0.5, sp.y, w * frac, 7.0), col)
		if e.constructing:
			draw_rect(Rect2(sp.x - w * 0.5, sp.y + 10.0, w * e.built, 3.0), Color(0.4, 0.7, 1.0))
		elif not e.is_building and e.kind == "harvester" and e.cargo > 0.0:
			draw_rect(Rect2(sp.x - w * 0.5, sp.y + 10.0, w * e.cargo / 500.0, 3.0), Color(0.3, 1.0, 0.9))
	for e in main.selected:
		if is_instance_valid(e) and e.is_building and (e.kind == "barracks" or e.kind == "factory"):
			var a: Vector3 = e.exit_point()
			var b: Vector3 = e.rally
			if not cam.is_position_behind(a) and not cam.is_position_behind(b):
				var sa := cam.unproject_position(G.lifted(a))
				var sb := cam.unproject_position(G.lifted(b))
				draw_line(sa, sb, Color(0.4, 1.0, 0.5, 0.8), 2.0)
				draw_circle(sb, 5.0, Color(0.4, 1.0, 0.5, 0.9))
	for e in main.selected:
		var wps = e.get("waypoints") if is_instance_valid(e) else null
		if not (wps is Array) or wps.is_empty():
			continue
		# Job change #71: numbered dots, one per leg, so the player can read the planned route.
		var prev: Vector3 = e.position
		var font := get_theme_default_font()
		var pts: Array = e.path_points()
		for i in range(pts.size()):
			var p: Vector3 = pts[i]
			if not cam.is_position_behind(prev) and not cam.is_position_behind(p):
				var sa := cam.unproject_position(G.lifted(prev))
				var sb := cam.unproject_position(G.lifted(p))
				draw_line(sa, sb, Color(0.6, 0.85, 1.0, 0.7), 1.5)
				draw_circle(sb, 4.0, Color(0.6, 0.85, 1.0, 0.9))
				Labels.backed(self, font, sb + Vector2(6.0, -6.0), str(i + 1), 14, Color(0.85, 0.95, 1.0))
			prev = p
	# Job change #187: the orders list of the selection: lettered posts, steady colour, a card in the corner.
	var plan_unit = null
	for e in main.selected:
		if is_instance_valid(e) and e.get("plan") is Array and not e.plan.is_empty():
			plan_unit = e
			break
	if plan_unit != null:
		var pfont := get_theme_default_font()
		var prev2: Vector3 = plan_unit.position
		for i in range(plan_unit.plan.size()):
			var pe: Dictionary = plan_unit.plan[i]
			var pp: Vector3 = G.OrdersList.dest(plan_unit, pe)
			if cam.is_position_behind(pp) or cam.is_position_behind(prev2):
				prev2 = pp
				continue
			var done: bool = i < plan_unit.plan_i
			var col := Color(0.55, 0.6, 0.65, 0.6) if done else (Color(1.0, 0.85, 0.35, 0.95) if i == plan_unit.plan_i else Color(0.75, 0.9, 1.0, 0.85))
			var sp2 := cam.unproject_position(G.lifted(pp))
			draw_line(cam.unproject_position(G.lifted(prev2)), sp2, Color(col.r, col.g, col.b, 0.4), 1.5)
			draw_circle(sp2, 6.0, col)
			Labels.backed(self, pfont, sp2 + Vector2(8.0, -8.0), G.OrdersList.label(i), 16, col)
			prev2 = pp
	# Job change #82: the patrol route of each selected unit (points P1, P2, ...; a loop closes back to P1).
	for e in main.selected:
		var pts = e.get("patrol") if is_instance_valid(e) else null
		if not (pts is Array) or pts.is_empty():
			continue
		var font := get_theme_default_font()
		var n: int = pts.size()
		for i in range(n):
			if i + 1 >= n and not e.patrol_loop:
				break
			var pa: Vector3 = pts[i]
			var pb: Vector3 = pts[(i + 1) % n]
			if not cam.is_position_behind(pa) and not cam.is_position_behind(pb):
				draw_line(cam.unproject_position(G.lifted(pa)), cam.unproject_position(G.lifted(pb)), Color(0.6, 1.0, 0.8, 0.6), 1.5)
		for i in range(n):
			var pp: Vector3 = pts[i]
			if cam.is_position_behind(pp):
				continue
			var sp := cam.unproject_position(G.lifted(pp))
			draw_circle(sp, 4.0, Color(0.6, 1.0, 0.8, 0.9))
			Labels.backed(self, font, sp + Vector2(6.0, -6.0), "P%d" % (i + 1), 14, Color(0.8, 1.0, 0.9))
	# Change #13 (sight ring): a selected sensor draws its sight range on the ground,
	# so the player can see what it covers and when deploying (V) widens it.
	for e in main.selected:
		if not is_instance_valid(e) or e.get("kind") != "sensor":
			continue
		var r: float = e.sight_now()
		var ring := PackedVector2Array()
		for i in range(49):
			var a := TAU * float(i) / 48.0
			var gp: Vector3 = e.position + Vector3(cos(a), 0.0, sin(a)) * r
			if cam.is_position_behind(gp):
				continue
			ring.append(cam.unproject_position(G.lifted(gp)))
		if ring.size() > 2:
			draw_polyline(ring, Color(0.6, 0.85, 1.0, 0.5), 1.5)
	if main.dragging:
		var r := Rect2(main.drag_start, get_local_mouse_position() - main.drag_start).abs()
		draw_rect(r, Color(0.3, 1.0, 0.4, 0.12))
		draw_rect(r, Color(0.3, 1.0, 0.4, 0.9), false, 1.5)
	var mp := get_local_mouse_position()
	var font := ThemeDB.fallback_font
	if main.mode == "amove":
		Labels.backed(self, font, mp + Vector2(18, -6), "ATTACK-MOVE", 15, Color(1.0, 0.5, 0.4))
	elif main.mode == "place":
		Labels.backed(self, font, mp + Vector2(18, -6), "Click to place   (Shift: place more, right-click: cancel)", 14, Color.WHITE)


## Control groups (Job change #72): a numbered flag over each grouped unit (C toggles), and a bar listing
## each group with its unit count and task text. Switch "groups_ui" turns both off; the groups still work.
## Job change (guard feedback): the distinct friendly things that units in `list` are guarding right now.
static func guard_targets(list: Array) -> Array:
	var out: Array = []
	for u in list:
		if not is_instance_valid(u) or not u.alive:
			continue
		var t = u.guard_of
		if t != null and is_instance_valid(t) and t.alive and not out.has(t):
			out.append(t)
	return out


## Job change (guard feedback): the one thing a group is guarding, or null (a group guarding two things shows none).
static func guard_target_of(list: Array):
	var ts := guard_targets(list)
	return ts[0] if ts.size() == 1 else null


## Job change (guard feedback): a small shield over every unit or building that has a guard on it.
## Job change #111 step 1: the squad leader's bubble over the pending proposal (Y yes / N no, auto after DECIDE_SECS).
## It counts game time, so it freezes while paused.
func _draw_leader_bubble(cam: Camera3D) -> void:
	var st = G.staff[G.PLAYER]
	if st == null or st.pending.is_empty() or not st.pending.has("auto_at"):
		return
	var ld = st.pending["sq"].leader
	if ld == null or not is_instance_valid(ld) or not ld.alive or not ld.visible:
		return
	var wp: Vector3 = ld.position + Vector3(0.0, ld.height + 2.4, 0.0)
	if cam.is_position_behind(wp):
		return
	var secs := int(ceil(maxf(0.0, st.pending["auto_at"] - G.time)))
	var text := "%s [Y yes / N no: auto in %ds]" % [st.pending.get("text", ""), secs]
	var font := ThemeDB.fallback_font
	var c := cam.unproject_position(G.lifted(wp))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
	var box := Rect2(c + Vector2(-w * 0.5, -30.0), Vector2(w, 22.0))
	draw_rect(box, Color(0.05, 0.08, 0.14, 0.9))
	draw_rect(box, Color(1.0, 0.85, 0.4), false, 1.5)
	draw_string(font, box.position + Vector2(8.0, 15.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


## Job change #174 (display only, steady): a ring and a small tag on each plateau your men garrison.
func _draw_garrison(cam: Camera3D) -> void:
	if not G.Features.on("hill_garrison") or not G.HighView.on():
		return
	var font := ThemeDB.fallback_font
	for idx in G.HillGarrison.counts[G.PLAYER]:
		var n: int = int(G.HillGarrison.counts[G.PLAYER][idx])
		if n <= 0 or idx >= G.hills.size():
			continue
		var c: Vector3 = G.cell_center(G.hills[idx]["hill"])
		_ring(cam, c, 8.0, Color(0.6, 0.85, 1.0, 0.5))
		if not cam.is_position_behind(c):
			var sp := cam.unproject_position(G.lifted(c))
			if Labels.names_on:
				Labels.backed(self, font, sp + Vector2(-40.0, -10.0), "Garrison: %d" % n, 13, Color(0.8, 0.92, 1.0))


## Job change #170 (display only): a ring where an officer is gathering a squad, and for each selected
## squad a star over the leader with thin lines to the members. Switch "squad_view" (F4) turns it off.
func _draw_squad_view(cam: Camera3D) -> void:
	if not G.Features.on("squad_view"):
		return
	var font := ThemeDB.fallback_font
	for sq in G.squads[G.PLAYER]:
		if Labels.names_on and sq.on_post() and sq.leader != null and is_instance_valid(sq.leader):
			var at: Vector3 = sq.leader.position
			if not cam.is_position_behind(at):
				Labels.backed(self, font, cam.unproject_position(G.lifted(at)) + Vector2(-24.0, 22.0), "on post", 13, Color(0.75, 0.9, 0.75))
	for sq in G.squads[G.PLAYER]:
		if sq.gathering and not sq.living().is_empty():
			_ring(cam, sq.gather_pos, 7.0, Color(0.75, 0.85, 1.0, 0.75))
			if not cam.is_position_behind(sq.gather_pos):
				var sp := cam.unproject_position(G.lifted(sq.gather_pos))
				if Labels.names_on:
					Labels.backed(self, font, sp + Vector2(-30.0, -8.0), "%s: %s" % [sq.name, G.SquadView.here_text(sq)], 14, Color(0.85, 0.92, 1.0))
	var rm: Dictionary = G.Reinforce.mission[G.PLAYER]   # #188b: steady marker on the squad being reinforced + line to staging
	if not rm.is_empty() and is_instance_valid(rm["sq"]) and not rm["sq"].living().is_empty():
		var rc: Vector3 = rm["sq"]._centre()
		_ring(cam, rc, 4.0, Color(0.6, 0.9, 1.0, 0.7))
		if not cam.is_position_behind(rc) and not cam.is_position_behind(rm["staging"]):
			_ring(cam, rm["staging"], 2.5, Color(0.6, 0.9, 1.0, 0.5))
			draw_line(cam.unproject_position(G.lifted(rc)), cam.unproject_position(G.lifted(rm["staging"])), Color(0.6, 0.9, 1.0, 0.35), 1.0)
	var shown := []
	for e in main.selected:
		if is_instance_valid(e) and not e.is_building and e.squad != null and not shown.has(e.squad):
			shown.append(e.squad)
	for sq in shown:
		var ld = sq.leader
		if ld == null or not is_instance_valid(ld) or not ld.alive or cam.is_position_behind(ld.position):
			continue
		var a := cam.unproject_position(G.lifted(ld.position))
		for m in sq.living():
			if m != ld and not cam.is_position_behind(m.position):
				draw_line(a, cam.unproject_position(G.lifted(m.position)), Color(1.0, 0.9, 0.5, 0.35), 1.0)
		var top := cam.unproject_position(G.lifted(ld.position + Vector3(0.0, ld.height + 1.6, 0.0)))
		if Labels.names_on:
			Labels.backed(self, font, top + Vector2(-18.0, -4.0), "* %s" % sq.name, 14, Color(1.0, 0.9, 0.5))


## Job change #180: a squad in contact. ONE expanding ring that fades over ~1.2 s when the attack starts,
## then a steady ring + name tag (no blinking) while it stays in contact; an edge arrow when it is off screen.
func _draw_squad_attacks(cam: Camera3D) -> void:
	if G.SquadAttack.state.is_empty():
		return
	var vp := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var warn := Color(1.0, 0.55, 0.3)
	for sq in G.squads[G.PLAYER]:
		if not G.SquadAttack.state.has(sq) or sq.living().is_empty():
			continue
		var p := G.SquadAttack.pulse_progress(sq)
		var centre: Vector3 = sq._centre()
		if p < 1.0:
			_ring(cam, centre, lerpf(2.0, 12.0, p), Color(warn.r, warn.g, warn.b, 0.9 * (1.0 - p)))
		if not G.SquadAttack.in_contact(sq):
			continue
		var behind := cam.is_position_behind(centre)
		var sp := cam.unproject_position(G.lifted(centre))
		if not behind and not G.HitArc.off_screen(sp, vp):
			_ring(cam, centre, 6.0, Color(warn.r, warn.g, warn.b, 0.55))
			Labels.backed(self, font, sp + Vector2(-40.0, -26.0), "%s: under attack" % sq.name, 14, warn)
		else:
			if behind:
				sp = vp * 0.5 - (sp - vp * 0.5)
			var ep: Vector2 = G.HitArc.edge_point(sp, vp)
			var dir: Vector2 = (sp - vp * 0.5).normalized()
			var perp := Vector2(-dir.y, dir.x)
			var tri := PackedVector2Array([ep + dir * 14.0, ep - dir * 8.0 + perp * 12.0, ep - dir * 8.0 - perp * 12.0])
			draw_colored_polygon(tri, Color(warn.r, warn.g, warn.b, 0.85))
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0, 0, 0, 0.7), 2.0)


func _ring(cam: Camera3D, centre: Vector3, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var gp: Vector3 = centre + Vector3(cos(TAU * i / 32.0), 0.0, sin(TAU * i / 32.0)) * r
		if not cam.is_position_behind(gp):
			pts.append(cam.unproject_position(G.lifted(gp)))
	if pts.size() > 2:
		draw_polyline(pts, col, 2.0)


func _draw_guard_shields(cam: Camera3D) -> void:
	if not G.Features.on("guard"):
		return
	var targets: Array = guard_targets(G.units)
	for t in targets:
		if not t.visible:
			continue
		var wp: Vector3 = t.position + Vector3(0.0, t.height + 1.6, 0.0)
		if cam.is_position_behind(wp):
			continue
		var c := cam.unproject_position(G.lifted(wp)) + Vector2(0.0, -14.0)
		if not (is_finite(c.x) and is_finite(c.y)) or absf(c.x) > 20000.0 or absf(c.y) > 20000.0:
			continue   # a NaN or huge screen point makes the polygon fail to triangulate
		var shield := PackedVector2Array([
			c + Vector2(-6, -7), c + Vector2(6, -7), c + Vector2(6, 0), c + Vector2(0, 8), c + Vector2(-6, 0)])
		draw_colored_polygon(shield, Color(0.6, 0.9, 1.0, 0.9))
		draw_polyline(shield + PackedVector2Array([shield[0]]), Color(0.05, 0.1, 0.2), 1.5)


func _draw_groups(cam: Camera3D) -> void:
	if not main.group_flags or not G.Features.on("groups_ui"):
		return
	var font := ThemeDB.fallback_font
	var bar := 0
	for n in range(1, 10):
		if not main.groups.has(n):
			continue
		var alive: Array = main.groups[n].filter(func(u): return is_instance_valid(u) and u.alive)
		if alive.is_empty():
			continue
		var col := Color.from_hsv(float(n - 1) / 9.0, 0.55, 1.0)
		for u in alive:
			if not u.visible:
				continue
			var wp: Vector3 = u.position + Vector3(0.0, u.height + 1.6, 0.0)
			if cam.is_position_behind(wp):
				continue
			var sp := cam.unproject_position(G.lifted(wp))
			draw_rect(Rect2(sp.x - 9.0, sp.y - 9.0, 18.0, 16.0), Color(0, 0, 0, 0.6))
			draw_string(font, Vector2(sp.x - 7.0, sp.y + 4.0), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		var line := "[%d] %d unit%s: %s" % [n, alive.size(), "" if alive.size() == 1 else "s", GroupTools.label(alive)]
		var gt = guard_target_of(alive)
		if gt != null:   # Job change (guard feedback): say what the group guards
			line += " - guarding %s" % main._entity_name(gt)
		Labels.backed(self, font, Vector2(14.0, size.y - 60.0 - 22.0 * bar), line, 15, col)
		bar += 1


## #121: red chevrons on the ground beside hit units/buildings, and border wedges for victims off screen.
func _draw_hit_arcs(cam: Camera3D) -> void:
	if G.hitarcs.is_empty():
		return
	var vp := get_viewport_rect().size
	var col: Color = G.TEAM_COLORS[G.ENEMY]
	var sm: float = G.HitArc.size_mult()
	var edge: Array = []
	for i in range(G.hitarcs.size() - 1, -1, -1):   # newest first
		var a: Dictionary = G.hitarcs[i]
		var v = a["victim"]
		var alive: bool = is_instance_valid(v) and v.alive
		var pos: Vector3 = v.position if alive else a["pos"]
		a["pos"] = pos
		var rad: float = v.radius if alive else 1.0
		var behind := cam.is_position_behind(pos)
		var sp := cam.unproject_position(pos)
		if behind:
			sp = vp * 0.5 - (sp - vp * 0.5)   # mirrored point: still points the right way
		if not behind and not G.HitArc.off_screen(sp, vp):
			var f: float = G.HitArc.fade(a, G.HitArc.LIFE)
			if f > 0.0:
				var pts3 := G.HitArc.chevron(a, pos, rad, sm)
				var pts := PackedVector2Array()
				for p3 in pts3:
					pts.append(cam.unproject_position(G.lifted(p3)))
				draw_polyline(pts, Color(0, 0, 0, 0.7 * f), 7.0)
				draw_polyline(pts, Color(col.r, col.g, col.b, 0.95 * f), 4.0)
		elif edge.size() < G.HitArc.MAX_EDGE:
			edge.append([sp, G.HitArc.fade(a, G.HitArc.EDGE_LIFE)])
	for e in edge:
		if e[1] <= 0.0:
			continue
		var ep: Vector2 = G.HitArc.edge_point(e[0], vp)
		var dir: Vector2 = (e[0] - vp * 0.5).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var sz := 22.0 * sm
		var tri := PackedVector2Array([ep + dir * sz * 0.6, ep - dir * sz * 0.6 + perp * sz * 0.8, ep - dir * sz * 0.6 - perp * sz * 0.8])
		draw_colored_polygon(tri, Color(col.r, col.g, col.b, 0.9 * e[1]))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0, 0, 0, 0.7 * e[1]), 2.0)


## Job change #112 step 2: ranked ghost markers (1-3) with a reason, plus the weapon range ring at the best spot
## and at the spot under the mouse while placing a defense.
func _draw_spot_hints(cam: Camera3D) -> void:
	if main.mode != "place" or main.spot_list.is_empty():
		return
	var font := ThemeDB.fallback_font
	var rng: float = float(G.BUILDINGS[main.place_kind].get("range", 18.0))
	for i in main.spot_list.size():
		var sp: Dictionary = main.spot_list[i]
		var wp: Vector3 = G.lifted(sp["pos"])
		if cam.is_position_behind(wp):
			continue
		var scr := cam.unproject_position(wp)
		var col := Color(1.0, 0.85, 0.2, 0.95) if i == 0 else Color(0.5, 0.9, 1.0, 0.9)
		draw_arc(scr, 16.0, 0.0, TAU, 24, col, 3.0)
		_spot_text(font, scr, i, sp, col, 16.0, 18)
		if i == 0:
			_draw_range_ring(cam, sp["pos"], rng, Color(1.0, 0.85, 0.2, 0.5))
	if main.ghost != null:
		_draw_range_ring(cam, main.ghost.position, rng, Color(0.4, 1.0, 0.5, 0.5))


## #139: ring number on a dark disc, the reason in a readable pill (mode all / selected = first + hovered / off),
## and a hover tooltip saying what the marker is. Pills stack instead of overlapping each other or the HUD cards.
const SPOT_TIP := "Suggested position %d: %s. Click the ring to send your selected tanks/mortars there (numpad %d)."


func _spot_text(font: Font, scr: Vector2, i: int, sp: Dictionary, col: Color, ring_r: float, fs: int, units := false) -> void:
	var cd: float = main.cam.dist
	var size_f := Labels.font_size(fs, cd)
	draw_circle(scr, ring_r - 1.0, Color(0.05, 0.07, 0.1, 0.55))
	var num := str(i + 1)
	draw_string(font, scr + Vector2(-size_f * 0.3, size_f * 0.35), num, HORIZONTAL_ALIGNMENT_LEFT, -1, size_f, col)
	var hover: bool = scr.distance_to(get_local_mouse_position()) < ring_r + 8.0
	var m := Labels.mode()
	var show_text: bool = m == "all" or (m == "selected" and (i == 0 or hover))
	if show_text:
		Labels.pill(self, font, scr + Vector2(ring_r + 6.0, 0.0), "%d: %s" % [i + 1, sp["reason"]], size_f - 2, Color(1, 1, 1, 0.97), Rect2(Vector2.ZERO, size), scr.x - ring_r - 6.0)
	if hover:
		_tip = SPOT_TIP % [i + 1, sp["reason"], i + 1] if units else "Placement idea %d: %s. Click it to build there." % [i + 1, sp["reason"]]
		_tip_at = scr
	if not _tip_seen and show_text:
		_tip_seen = true
		main.hud.message("Numbered rings are suggested positions. Hover one to read what it is.", Color(0.8, 0.95, 1.0))


func _draw_range_ring(cam: Camera3D, centre: Vector3, r: float, col: Color) -> void:
	var prev := Vector2.ZERO
	for k in 33:
		var a := TAU * float(k) / 32.0
		var wp: Vector3 = G.lifted(centre + Vector3(cos(a) * r, 0.0, sin(a) * r))
		if cam.is_position_behind(wp):
			prev = Vector2.ZERO
			continue
		var scr := cam.unproject_position(wp)
		if k > 0 and prev != Vector2.ZERO:
			draw_line(prev, scr, col, 2.0)
		prev = scr


## Job change #112 step 3: ranked station markers for selected tanks/mortars (numpad 1-3 or click sends them).
func _draw_unit_spots(cam: Camera3D) -> void:
	if main.mode != "" or main.unit_spots.is_empty():
		return
	var font := ThemeDB.fallback_font
	for i in main.unit_spots.size():
		var sp: Dictionary = main.unit_spots[i]
		var wp: Vector3 = G.lifted(sp["pos"])
		if cam.is_position_behind(wp):
			continue
		var scr := cam.unproject_position(wp)
		var col := Color(1.0, 0.85, 0.2, 0.95) if i == 0 else Color(0.5, 0.9, 1.0, 0.9)
		draw_arc(scr, 14.0, 0.0, TAU, 24, col, 2.5)
		_spot_text(font, scr, i, sp, col, 14.0, 16, true)


## Job change #114: the player's Sensor Drones show a faint full-circle edge (it sees all round) and a slowly
## rotating wedge so the player can read range and "where it looks". Visual only; brighter when selected.
const CONE_TURN_SECS := 6.0
const CONE_HALF_ANGLE := 0.45


func _draw_sensor_cones(cam: Camera3D) -> void:
	if not G.Features.on("sensor_beam"):
		return
	var sweep := TAU * fmod(float(Time.get_ticks_msec()) / 1000.0, CONE_TURN_SECS) / CONE_TURN_SECS
	for e in G.units:
		if not is_instance_valid(e) or not e.alive or not e.visible or e.get("kind") != "sensor" or e.team != G.PLAYER:
			continue
		var r: float = e.sight_now()
		var bright: float = 1.0 if e.selected else 0.55
		_draw_range_ring(cam, e.position, r, Color(0.6, 0.85, 1.0, 0.22 * bright))
		var pts := PackedVector2Array()
		pts.append(cam.unproject_position(G.lifted(e.position)))
		for k in range(9):
			var a: float = sweep - CONE_HALF_ANGLE + 2.0 * CONE_HALF_ANGLE * float(k) / 8.0
			var gp: Vector3 = e.position + Vector3(cos(a), 0.0, sin(a)) * r
			if cam.is_position_behind(gp):
				pts.clear()
				break
			pts.append(cam.unproject_position(G.lifted(gp)))
		if pts.size() > 3:
			draw_colored_polygon(pts, Color(0.7, 0.9, 1.0, 0.16 * bright))


## Job change #172: while units are selected or a building is being placed, a small "^ High ground" tag beside the
## cursor when it points at raised ground, so the player knows the spot gives the bonus. Steady, display only.
func _draw_height_hint(cam: Camera3D) -> void:
	if G.hills.is_empty() or not G.HighView.on() or main.test_mode != "":
		return
	var any_sel := false
	for e in main.selected:
		if is_instance_valid(e) and not e.is_building and e.team == G.PLAYER:
			any_sel = true
			break
	if not any_sel and main.ghost == null:
		return
	var mp := get_viewport().get_mouse_position()
	var gp: Vector3 = G.HighView.ground_point(cam, mp)
	if gp == Vector3.INF or G.level_at(gp) <= 0:
		return
	var txt := "^ High ground" if G.level_at(gp) > 1 else "^ Ramp up"
	Labels.pill(self, ThemeDB.fallback_font, mp + Vector2(18.0, 26.0), txt, 14, Color(0.95, 0.85, 0.35), Rect2(Vector2.ZERO, size))
