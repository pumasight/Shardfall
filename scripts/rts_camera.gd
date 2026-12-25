extends Node3D
## RTS camera. Pan: WASD / arrows / screen edges / middle-drag. Rotate: Q / E. Zoom: wheel.

var cam: Camera3D
var dist := 48.0
var yaw := 0.0
var pitch := deg_to_rad(56.0)
var shake := 0.0
var mid_drag := false
## Follow mode (F3): the camera glides after the selection. main.gd sets follow_pos to a function that returns the
## Vector3 to follow, or null. WASD / arrows or a middle-drag stop it and set follow_dropped so main can say so.
var follow_on := false
var follow_pos := Callable()
var follow_dropped := false
const FOLLOW_RATE := 6.0
## Edge scrolling (#98): the cursor this many px from a window edge pans the map. Speed ramps from
## EDGE_MIN at the inner edge of the band to full speed at the border, so a slow nudge is possible.
const EDGE_BAND := 24.0   # default band; the Options choice is edge_band below
## Job change #98 step 5b: band width (px) and speed multiplier, chosen in the level panel and saved in camera.cfg.
static var edge_band := 24.0
## Tim 2026-12-24: over the right-hand panel only this thin strip at the window border (the war frame) scrolls,
## so reaching for the scrollbar does not move the map. main.gd sets panel_rect to the panel's screen rect.
const PANEL_BAND := 6.0
var panel_rect := Callable()
static var edge_speed := 1.0
const EDGE_MIN := 0.3
## The cursor must sit in the band this long before the map moves, so crossing the screen to a panel
## does not drag the view along.
const EDGE_DWELL := 0.15
var edge_dwell := 0.0
## Job change #98 step 2: main.gd sets this to a function that returns true while a panel is open or a
## drag is in progress. The edge pan stays off then, so a panel near the border never moves the map.
var blocked := Callable()
## Job change #98c: same check, but returns the reason text ("" when free) for the debug line.
var blocked_why := Callable()
## Job change #98 step 5a: feature switch for edge scrolling, saved in user://camera.cfg (default ON).
## Tests set `edge_scroll_on` directly; `load_settings()` reads the file in _ready().
static var edge_scroll_on := true
const SETTINGS_PATH := "user://camera.cfg"


## Job change #98c step 1: SHARDFALL_DEBUG_EDGE=1 prints one edge-scroll status line per second (window,
## viewport and screen mouse, factor, blocked, clamp). Off in normal play.
var debug_edge := false
var _debug_next := 0.0
## True on a frame where the camera pivot was held back by the map clamp (the view is at the map edge).
var edge_clamped := false
## Set on a frame where the clamp held the camera while the cursor pushed; main.gd shows the "Map edge" note.
var edge_cue_pending := false


## True when the map clamp held the camera while the cursor was still pushing (edge pan non-zero).
static func edge_cue_due(clamped: bool, ep: Vector2) -> bool:
	return clamped and ep != Vector2.ZERO


func _ready() -> void:
	load_settings()
	debug_edge = OS.get_environment("SHARDFALL_DEBUG_EDGE") == "1"
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 800.0
	add_child(cam)
	cam.make_current()
	_apply()


func zoom(dir: float) -> void:
	dist = clampf(dist * (1.0 + 0.12 * dir), 16.0, 120.0)


func shake_at(p: Vector3, s: float) -> void:
	var d := p.distance_to(position)
	shake = minf(1.2, shake + s * 0.5 * clampf(1.0 - d / 90.0, 0.0, 1.0) * G.Features.feel_scale())


## Pan direction from the cursor (x: right, y: forward), each axis -1..1. Zero when the cursor is outside the
## window or away from the edges. Left and top border push toward -x and +y; right and bottom the opposite.
func edge_pan(mp: Vector2, vs: Vector2) -> Vector2:
	if mp.x < 0.0 or mp.y < 0.0 or mp.x > vs.x or mp.y > vs.y:
		return Vector2.ZERO
	if panel_rect.is_valid() and (panel_rect.call() as Rect2).has_point(mp) \
			and minf(minf(mp.x, vs.x - mp.x), minf(mp.y, vs.y - mp.y)) >= PANEL_BAND:
		return Vector2.ZERO
	return Vector2(
		-_edge_factor(mp.x) + _edge_factor(vs.x - mp.x),
		_edge_factor(mp.y) - _edge_factor(vs.y - mp.y))


## Speed factor for a cursor d px from one border: 0 outside the band, EDGE_MIN at the inner edge, 1 at the border.
func _edge_factor(d: float) -> float:
	if d >= edge_band:
		return 0.0
	var t := 1.0 - d / edge_band
	return EDGE_MIN + (1.0 - EDGE_MIN) * t


## True when main.gd says edge scrolling must wait (open panel, drag in progress). False if no check is set.
func edge_blocked() -> bool:
	return blocked.is_valid() and bool(blocked.call())


## True when the map may pan from the screen edge: the switch is on and nothing blocks it.
func edge_active() -> bool:
	return edge_scroll_on and not edge_blocked()


static func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		edge_scroll_on = bool(cf.get_value("camera", "edge_scroll", true))
		edge_band = float(cf.get_value("camera", "edge_band", 24.0))
		edge_speed = float(cf.get_value("camera", "edge_speed", 1.0))


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("camera", "edge_scroll", edge_scroll_on)
	cf.set_value("camera", "edge_band", edge_band)
	cf.set_value("camera", "edge_speed", edge_speed)
	cf.save(SETTINGS_PATH)


## Adds the dwell delay:the edge pan only goes through once the cursor has sat in the band for EDGE_DWELL.
func edge_step(ep: Vector2, delta: float) -> Vector2:
	if ep == Vector2.ZERO:
		edge_dwell = 0.0
		return Vector2.ZERO
	edge_dwell += delta
	return ep * edge_speed if edge_dwell >= EDGE_DWELL else Vector2.ZERO


func _vectors() -> Array:
	return [Vector3(-sin(yaw), 0.0, -cos(yaw)), Vector3(cos(yaw), 0.0, -sin(yaw))]


func _process(delta: float) -> void:
	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.y -= 1.0
	if (Input.is_key_pressed(KEY_A) and not Input.is_key_pressed(KEY_CTRL)) or Input.is_key_pressed(KEY_LEFT):   # Ctrl+A selects the army
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if follow_on and mv != Vector2.ZERO:
		follow_on = false
		follow_dropped = true
	var vp := get_viewport()
	var mp := vp.get_mouse_position()
	var vs := vp.get_visible_rect().size
	var ep := Vector2.ZERO
	if DisplayServer.window_is_focused() and edge_active() and not follow_on:
		ep = edge_pan(mp, vs)
		mv += edge_step(ep, delta)
	else:
		edge_dwell = 0.0
	if debug_edge:
		_debug_edge(delta, mp, vs, ep)
	var v := _vectors()
	position += (v[1] * mv.x + v[0] * mv.y) * dist * 1.1 * delta
	if Input.is_key_pressed(KEY_Q):
		yaw += 1.6 * delta
	if Input.is_key_pressed(KEY_E):
		yaw -= 1.6 * delta
	if follow_on and follow_pos.is_valid():
		var tp = follow_pos.call()
		if tp is Vector3:
			var f := Vector3(tp.x, position.y, tp.z)
			position = position.lerp(f, minf(1.0, FOLLOW_RATE * delta))
	var pre := position
	position.x = clampf(position.x, 0.0, G.MAP)
	position.z = clampf(position.z, 0.0, G.MAP)
	edge_clamped = pre.x != position.x or pre.z != position.z
	edge_cue_pending = edge_cue_due(edge_clamped, ep)
	shake = move_toward(shake, 0.0, delta * 2.5)
	_apply()


## Debug line for the real window (SHARDFALL_DEBUG_EDGE=1): compare the viewport mouse with the screen mouse.
func _debug_edge(delta: float, mp: Vector2, vs: Vector2, ep: Vector2) -> void:
	_debug_next -= delta
	if _debug_next > 0.0:
		return
	_debug_next = 1.0
	var why: String = str(blocked_why.call()) if blocked_why.is_valid() else "?"
	print("EDGE why=[%s] focus=%s on=%s blocked=%s win_pos=%s win_size=%s vp_size=%s mouse_vp=%s mouse_screen=%s pan=%s dwell=%.2f clamped=%s pos=%s" % [
		why, DisplayServer.window_is_focused(), edge_scroll_on, edge_blocked(),
		DisplayServer.window_get_position(), DisplayServer.window_get_size(), vs,
		mp, DisplayServer.mouse_get_position(), ep, edge_dwell, edge_clamped, position])


func _apply() -> void:
	rotation = Vector3(0.0, yaw, 0.0)
	cam.position = Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist)
	cam.rotation = Vector3(-pitch, 0.0, 0.0)
	cam.h_offset = G.vis_rng.randf_range(-1.0, 1.0) * shake * 0.6
	cam.v_offset = G.vis_rng.randf_range(-1.0, 1.0) * shake * 0.6


func _unhandled_input(ev) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_MIDDLE:
		mid_drag = ev.pressed
	elif ev is InputEventMouseMotion and mid_drag:
		if follow_on:
			follow_on = false
			follow_dropped = true
		var v := _vectors()
		position += (-v[1] * ev.relative.x + v[0] * ev.relative.y) * dist * 0.0025
