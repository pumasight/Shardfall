# Shardfall - GPL-3.0-or-later
# Mouse picking, ground hit tests, hover info and building placement. (layer of the main scene script, see docs/ARCHITECTURE.md)
extends "res://scripts/game/game_world.gd"

func ground_at(sp: Vector2) -> Vector3:
	var c: Camera3D = cam.cam
	var o := c.project_ray_origin(sp)
	var d := c.project_ray_normal(sp)
	if absf(d.y) < 0.0001:
		return o
	var flat := o + d * (-o.y / d.y)
	if not G.relief:
		return flat
	return _hill_hit(o, d, flat)


## Change #103 step 3: the first point where the ray meets a raised plateau, returned flat (y=0) for the sim.
## Walks down from plateau height to the ground in small steps, then narrows the last step.
func _hill_hit(o: Vector3, d: Vector3, flat: Vector3) -> Vector3:
	if d.y >= 0.0:
		return flat
	var t0 := maxf(0.0, (Hills.HEIGHT + 0.01 - o.y) / d.y)
	var t1 := -o.y / d.y
	var prev := t0
	for i in range(1, 49):
		var t := lerpf(t0, t1, i / 48.0)
		var p := o + d * t
		if p.y <= G.ground_y(p):
			for k in 8:
				var mid := (prev + t) * 0.5
				var m := o + d * mid
				if m.y <= G.ground_y(m):
					t = mid
				else:
					prev = mid
			p = o + d * t
			return Vector3(p.x, 0.0, p.z)
		prev = t
	return flat


## #104 hover tag: after the mouse rests HOVER_DWELL seconds, show a two-line tag. Off while placing or dragging.
func _hover_tick(dt: float, mp: Vector2) -> void:
	if mode != "" or mouse_down or mp.distance_to(hover_pos) > 2.0:
		hover_pos = mp
		hover_t = 0.0
		if hover_shown:
			hud.show_info("", mp)
			hover_shown = false
		return
	hover_t += dt
	if not hover_shown and hover_t >= G.Info.HOVER_DWELL:
		var txt := _info_text_at(mp, true)
		if txt != "":
			hud.show_info(txt, mp)
			hover_shown = true

## Info text for whatever is under the mouse: a unit or building first, then scenery. `tag` = the short form.
func _info_text_at(sp: Vector2, tag: bool) -> String:
	var e = pick(sp)
	if e != null:
		var full: String = G.Info.text_for(e)
		return G.Info.tag_text(full) if tag else full
	var hit := scenery_hit(sp)
	if hit.is_empty():
		if G.hills.is_empty() or not G.HighView.on():
			return ""
		return G.HighView.ground_line(G.HighView.ground_point(cam.cam, sp))   # #172: height under the cursor
	if hit["kind"] == "crystal" and G.CrystalBars.on() and hit.has("node"):   # #173: the whole field, not one shard
		var ft: String = G.CrystalBars.text_for(G.CrystalBars.field_of(hit["node"]), shroud.state_at(hit["node"].position) if G.Features.on("shroud") else 2)
		if ft != "":
			return ft
	var full2 := G.Info.scenery_text(hit["kind"], float(hit.get("amount", -1.0)))
	return G.Info.tag_text(full2) if tag else full2

## Scenery under the screen point (#104): checks the ground point and a point at tree-crown height.
func scenery_hit(sp: Vector2) -> Dictionary:
	var c: Camera3D = cam.cam
	var o := c.project_ray_origin(sp)
	var d := c.project_ray_normal(sp)
	if absf(d.y) < 0.0001:
		return {}
	for h in [0.0, 2.0]:
		var t: float = (h - o.y) / d.y
		if t < 0.0:
			continue
		var hit := scenery_at_world(o + d * t)
		if not hit.is_empty():
			return hit
	return {}

## What scenery sits at a world point: {kind, amount?} or {}. Crystal and wreck nodes first, then tree/rock cells.
func scenery_at_world(p: Vector3) -> Dictionary:
	for cr in G.crystals:
		if not is_instance_valid(cr) or cr.amount <= 0.0:
			continue
		if Vector2(cr.position.x - p.x, cr.position.z - p.z).length() < 1.2:
			return {"kind": "wreck" if cr.is_wreck else "crystal", "amount": cr.amount, "node": cr}
	var cell := G.cell_of(p)
	if scenery_kind.has(cell):
		return {"kind": scenery_kind[cell]}
	return {}

func pick(sp: Vector2):
	var c: Camera3D = cam.cam
	var o := c.project_ray_origin(sp)
	var d := c.project_ray_normal(sp)
	var best = null
	var bt := INF
	for u in G.units:
		if not u.visible:
			continue
		var oc: Vector3 = G.lifted(u.center()) - o
		var t := oc.dot(d)
		if t < 0.0:
			continue
		var rr: float = maxf(u.radius + 0.4, u.height * 0.55)
		if oc.length_squared() - t * t <= rr * rr and t < bt:
			bt = t
			best = u
	var boss = commander_at(sp)
	if boss != null and (best == null or (best.team == G.PLAYER and best.squad == boss.squad)):
		return boss
	if best != null:
		return best
	for b in G.buildings:
		if not b.visible:
			continue
		var hx: float = b.size.x * G.CELL * 0.5
		var hz: float = b.size.y * G.CELL * 0.5
		var box := AABB(G.lifted(b.position) - Vector3(hx, 0.0, hz), Vector3(hx * 2.0, b.height + 1.0, hz * 2.0))
		if box.intersects_ray(o, d) != null:
			return b
	return null


## Tim 2026-12-24: the whole gold ring and the name tag select a commander, not just the man's body.
func commander_at(sp: Vector2):
	var c: Camera3D = cam.cam
	for sq in G.squads[G.PLAYER]:
		var u = sq.leader
		if u == null or not is_instance_valid(u) or not u.alive or not u.visible:
			continue
		var foot: Vector3 = G.lifted(u.position)
		if not c.is_position_behind(foot):
			var mid := c.unproject_position(foot)
			var reach: float = maxf(14.0, mid.distance_to(c.unproject_position(foot + c.global_transform.basis.x * 1.3)))
			if sp.distance_to(mid) <= reach:
				return u
		var tag = u._lead_mark.get_node_or_null("Tag") if u._lead_mark != null else null
		var head: Vector3 = foot + Vector3(0.0, 4.2, 0.0)
		if tag == null or c.is_position_behind(head):
			continue
		var k: float = tag.pixel_size * c.get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(c.fov) * 0.5))
		var half := Vector2(tag.text.length() * tag.font_size * 0.28, tag.font_size * 0.65) * k
		var at := c.unproject_position(head) - Vector2(0.0, tag.offset.y * k)
		if Rect2(at - half, half * 2.0).has_point(sp):
			return u
	return null


func _crystal_at(p: Vector3):
	var best = null
	var bd := 12.0
	for c in G.crystals:
		if c.amount < 5.0:
			continue
		var d := p.distance_squared_to(c.position)
		if d < bd:
			bd = d
			best = c
	return best


func _cancel_mode() -> void:
	mode = ""
	spot_list = []
	if ghost != null:
		ghost.queue_free()
		ghost = null


func _rect_gap(a0: Vector2i, a_s: Vector2i, b0: Vector2i, b_s: Vector2i) -> int:
	var dx := maxi(0, maxi(b0.x - (a0.x + a_s.x), a0.x - (b0.x + b_s.x)))
	var dy := maxi(0, maxi(b0.y - (a0.y + a_s.y), a0.y - (b0.y + b_s.y)))
	return maxi(dx, dy)


func _valid_place(kind: String, c0: Vector2i) -> bool:
	var s: Vector2i = G.BUILDINGS[kind]["size"]
	if c0.x < 1 or c0.y < 1 or c0.x + s.x >= G.N or c0.y + s.y >= G.N:
		return false
	if not G.area_free(c0, s):
		return false
	for u in G.units:
		if u.team != G.PLAYER and u.visible:
			var uc: Vector2i = G.cell_of(u.position)
			if uc.x >= c0.x and uc.x < c0.x + s.x and uc.y >= c0.y and uc.y < c0.y + s.y:
				return false
	for b in G.buildings:
		if b.team == G.PLAYER and _rect_gap(c0, s, b.cell0, b.size) <= 6:
			return true
	return false


func _try_place() -> void:
	if not place_ok:
		hud.message("Can't build there - stay close to your base", Color(1.0, 0.6, 0.4))
		return
	var cost: int = G.BUILDINGS[place_kind]["cost"]
	if G.money[0] < cost:
		hud.message("Not enough credits", Color(1.0, 0.6, 0.4))
		_cancel_mode()
		return
	_place_now(place_kind, place_c0)
	if not Input.is_key_pressed(KEY_SHIFT):
		_cancel_mode()


## Job change #95 part 2: the player's placement, shared with replay playback (replay_place).
func _place_now(kind: String, c0: Vector2i) -> void:
	G.money[0] -= int(G.BUILDINGS[kind]["cost"])
	ReplayRec.record_place(kind, c0)
	spawn_building(kind, G.PLAYER, c0, false)


## Replay playback of a recorded placement. Returns false if it can no longer be done (a divergence).
func replay_place(kind: String, c0: Vector2i) -> bool:
	var cost: int = G.BUILDINGS[kind]["cost"]
	if G.money[0] < cost or not _valid_place(kind, c0):
		return false
	G.money[0] -= cost
	spawn_building(kind, G.PLAYER, c0, false)
	return true


## Job change #95 part 2: the player's train button, recorded for replays.
func player_train(kind: String) -> bool:
	if not G.queue_unit(G.PLAYER, kind):
		return false
	ReplayRec.record_train(kind)
	return true


# ---------------------------------------------------------------- self-test (developer use)

func _auto_place(kind: String) -> bool:
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	if hq == null:
		return false
	var cost: int = G.BUILDINGS[kind]["cost"]
	if G.money[0] < cost or not G.can_build(G.PLAYER, kind):
		return false
	var s: Vector2i = G.BUILDINGS[kind]["size"]
	for r in range(3, 12):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c0 := Vector2i(hq.cell0.x + dx, hq.cell0.y + dy)
				if _valid_place(kind, c0) and G.area_free(c0 - Vector2i.ONE, s + Vector2i(2, 2)):
					_place_now(kind, c0)
					return true
	return false


# Nearest walkable cell to c (base buildings sit on the base cell itself).
func _free_cell_near(c: Vector2i) -> Vector2i:
	for r in range(0, 14):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if G.is_open(c + Vector2i(dx, dy)):
					return c + Vector2i(dx, dy)
	return c
