extends Node3D
# Shardfall - GPL-3.0-or-later
## Dev tool: renders one small icon per unit/building (art look "new") into assets/ui/icons_new/.
## Icons are pictures of our own models (Canopus CC-BY, Kenney CC0), so no extra licence is needed.
## Run (windowed, closes itself): SHARDFALL_ART=new godot --path . res://tools/icons.tscn

const Models = preload("res://scripts/models.gd")
const SIZE := 96


func _ready() -> void:
	if load("res://scripts/display_guard.gd").refuse_on_main_display(get_tree(), true):
		return
	DisplayServer.window_set_title("TEST - icon maker")
	var kinds: Array = []
	for k in G.BUILD_ORDER:
		kinds.append(["b", k])
	for k in G.UNIT_ORDER:
		kinds.append(["u", k])
	var out_dir := ProjectSettings.globalize_path("res://assets/ui/icons_new")
	for e in kinds:
		var vp := SubViewport.new()
		vp.size = Vector2i(SIZE, SIZE)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var root := Node3D.new()
		vp.add_child(root)
		if e[0] == "b":
			Models.build_building(root, e[1], Color(0.3, 0.55, 1.0))
		else:
			Models.build_unit(root, e[1], Color(0.3, 0.55, 1.0))
		var bb := _aabb(root, Transform3D.IDENTITY)
		var ctr := bb.get_center()
		var r := maxf(bb.size.length() * 0.5, 0.5)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = r * 2.1
		vp.add_child(cam)
		cam.position = ctr + Vector3(1, 0.9, 1).normalized() * (r * 3.0)
		cam.look_at(ctr)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.8, 0.7, 0)
		vp.add_child(sun)
		var we := WorldEnvironment.new()
		we.environment = Environment.new()
		we.environment.background_mode = Environment.BG_CLEAR_COLOR
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
		vp.add_child(we)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var img := vp.get_texture().get_image()
		img.save_png("%s/%s.png" % [out_dir, e[1]])
		print("icon ", e[1], " ", bb.size)
		vp.queue_free()
	get_tree().quit()


func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var t := xf
	if n is Node3D:
		t = xf * n.transform
	if n is MeshInstance3D and n.mesh != null:
		out = t * n.mesh.get_aabb()
		first = false
	for c in n.get_children():
		var b := _aabb(c, t)
		if b.size != Vector3.ZERO:
			out = b if first else out.merge(b)
			first = false
	return out
