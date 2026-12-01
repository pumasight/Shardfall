extends Node3D
## RTS camera. Pan: WASD / arrows / screen edges / middle-drag. Rotate: Q / E. Zoom: wheel.

var cam: Camera3D
var dist := 48.0
var yaw := 0.0
var pitch := deg_to_rad(56.0)
var shake := 0.0
var mid_drag := false


func _ready() -> void:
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
	shake = minf(1.2, shake + s * 0.5 * clampf(1.0 - d / 90.0, 0.0, 1.0))


func _vectors() -> Array:
	return [Vector3(-sin(yaw), 0.0, -cos(yaw)), Vector3(cos(yaw), 0.0, -sin(yaw))]


func _process(delta: float) -> void:
	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.y -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	var vp := get_viewport()
	if DisplayServer.window_is_focused():
		var mp := vp.get_mouse_position()
		var vs := vp.get_visible_rect().size
		if mp.x >= 0.0 and mp.y >= 0.0 and mp.x <= vs.x and mp.y <= vs.y:
			if mp.x < 6.0:
				mv.x -= 1.0
			elif mp.x > vs.x - 6.0:
				mv.x += 1.0
			if mp.y < 6.0:
				mv.y += 1.0
			elif mp.y > vs.y - 6.0:
				mv.y -= 1.0
	var v := _vectors()
	position += (v[1] * mv.x + v[0] * mv.y) * dist * 1.1 * delta
	if Input.is_key_pressed(KEY_Q):
		yaw += 1.6 * delta
	if Input.is_key_pressed(KEY_E):
		yaw -= 1.6 * delta
	position.x = clampf(position.x, 0.0, G.MAP)
	position.z = clampf(position.z, 0.0, G.MAP)
	shake = move_toward(shake, 0.0, delta * 2.5)
	_apply()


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
		var v := _vectors()
		position += (-v[1] * ev.relative.x + v[0] * ev.relative.y) * dist * 0.0025
