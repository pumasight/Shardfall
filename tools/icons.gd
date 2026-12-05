extends Node3D
# Shardfall - GPL-3.0-or-later
## Dev tool: renders one small icon per unit/building (art look "new") into assets/ui/icons_new/.
## Icons are pictures of our own models (Canopus CC-BY, Kenney CC0), so no extra licence is needed.
## Run (windowed, closes itself): SHARDFALL_ART=new godot --path . res://tools/icons.tscn

const Models = preload("res://scripts/models.gd")
const ArtPalette = preload("res://scripts/art_palette.gd")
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
		img.convert(Image.FORMAT_RGBA8)
		_plate(img, e[0] == "b")
		img.save_png("%s/%s.png" % [out_dir, e[1]])
		print("icon ", e[1], " ", bb.size)
		vp.queue_free()
	get_tree().quit()


## #155 step 7: dark UI plate (palette UI_BG) under the model, thin accent rim: orange for buildings, cyan for units.
func _plate(img: Image, building: bool) -> void:
	var bg: Color = ArtPalette.UI_BG
	var rim: Color = ArtPalette.UI_ACCENT if building else ArtPalette.UI_ACCENT2
	rim = rim.darkened(0.35)
	var n := img.get_width()
	for y in n:
		for x in n:
			var c := img.get_pixel(x, y)
			var base := bg.lightened(0.06 * (1.0 - float(y) / n))   # faint top-to-bottom gradient
			var out := base.blend(c) if c.a < 1.0 else c
			out.a = 1.0
			var edge := minf(minf(x, n - 1 - x), minf(y, n - 1 - y))
			if edge < 2:
				out = rim
			img.set_pixel(x, y, out)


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
