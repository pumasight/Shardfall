extends Control
## Minimap. Left-click/drag moves the camera; right-click sends selected units there.

var main
var _t := 0.0
var ping_pos := Vector3.ZERO
var ping_t := 0.0


func ping(pos: Vector3) -> void:
	ping_pos = pos
	ping_t = 4.0


func _ready() -> void:
	custom_minimum_size = Vector2(230, 230)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true   # the camera view box must not spill onto the status card beside the map


func _process(delta: float) -> void:
	if ping_t > 0.0:
		ping_t -= delta
		queue_redraw()
	_t -= delta
	if _t <= 0.0:
		_t = 0.1
		queue_redraw()


func _draw() -> void:
	var k := size.x / G.MAP
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, size.x)), Color(0.2, 0.22, 0.15))
	var cs := G.CELL * k
	for c in main.obstacle_cells:
		draw_rect(Rect2(Vector2(c.x, c.y) * cs, Vector2(cs, cs)), Color(0.36, 0.34, 0.3))
	for c in G.crystals:
		if c.amount >= 30.0:
			draw_rect(Rect2(Vector2(c.position.x, c.position.z) * k - Vector2(1, 1), Vector2(2.5, 2.5)), Color(0.75, 0.55, 0.3) if c.is_wreck else Color(0.3, 1.0, 0.9))
	for b in G.buildings:
		if b.team == G.PLAYER or b.seen:
			var r := Rect2(Vector2(b.cell0.x, b.cell0.y) * cs, Vector2(b.size.x, b.size.y) * cs)
			draw_rect(r, G.TEAM_COLORS[b.team])
			if G.Features.colourblind() and b.team != G.PLAYER:
				draw_rect(r, Color.BLACK, false, 1.0)   # shape cue: enemy buildings outlined
	for u in G.units:
		if u.team == G.PLAYER or u.visible:
			var p := Vector2(u.position.x, u.position.z) * k
			if G.Features.colourblind() and u.team != G.PLAYER:   # shape cue: enemy units are diamonds
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -2.5), p + Vector2(2.5, 0), p + Vector2(0, 2.5), p + Vector2(-2.5, 0)]), G.TEAM_COLORS[u.team].lightened(0.3))
			else:
				draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), G.TEAM_COLORS[u.team].lightened(0.3))
	var cp := Vector2(main.cam.position.x, main.cam.position.z) * k
	var half: float = main.cam.dist * 0.7 * k
	draw_rect(Rect2(cp - Vector2(half, half * 0.6), Vector2(half * 2.0, half * 1.2)), Color(1, 1, 1, 0.8), false, 1.0)
	for m in G.Incoming.for_team(G.PLAYER):   # #119: approximate spot of an unseen shooter
		var ip := Vector2(m["pos"].x, m["pos"].z) * k
		var fade: float = clampf(1.0 - (G.time - m["t"]) / G.Incoming.TTL, 0.0, 1.0)
		draw_arc(ip, 7.0, 0.0, TAU, 20, Color(1.0, 0.7, 0.2, fade), 2.0)
		draw_circle(ip, 2.0, Color(1.0, 0.7, 0.2, fade))
	if ping_t > 0.0:
		var pp := Vector2(ping_pos.x, ping_pos.z) * k
		var pulse := fmod(4.0 - ping_t, 1.0)
		draw_arc(pp, 4.0 + pulse * 14.0, 0.0, TAU, 24, Color(1.0, 0.45, 0.35, ping_t / 4.0), 2.0)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, size.x)), Color(0.5, 0.5, 0.5), false, 1.0)


func _to_world(p: Vector2) -> Vector3:
	var k := size.x / G.MAP
	return Vector3(clampf(p.x / k, 0.0, G.MAP), 0.0, clampf(p.y / k, 0.0, G.MAP))


func _gui_input(ev) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			main.cam.position = _to_world(ev.position)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			main.order_move_to(_to_world(ev.position))
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		main.cam.position = _to_world(ev.position)
