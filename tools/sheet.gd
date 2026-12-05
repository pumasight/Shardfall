extends Node3D
## Dev tool: lays out every model in assets/ with labels, prints sizes, saves a screenshot.
## Run: godot --path . res://tools/sheet.tscn   (env SHEET_DIR=td etc.)

func _ready_title() -> void:
	DisplayServer.window_set_title("TEST - model sheet")


func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var t := xf
	if n is Node3D:
		t = xf * n.transform
	if n is MeshInstance3D and n.mesh != null:
		var a: AABB = t * n.mesh.get_aabb()
		out = a
		first = false
	for c in n.get_children():
		var b := _aabb(c, t)
		if b.size != Vector3.ZERO:
			out = b if first else out.merge(b)
			first = false
	return out


func _ready() -> void:
	if load("res://scripts/display_guard.gd").refuse_on_main_display(get_tree(), true):
		return
	_ready_title()
	var dir := OS.get_environment("SHEET_DIR")
	var files: Array = []
	for f in DirAccess.get_files_at("res://assets/" + dir):
		if f.ends_with(".glb") or f.ends_with(".obj"):
			files.append("res://assets/%s/%s" % [dir, f])
	files.sort()
	var cols := ceili(sqrt(files.size()))
	var sp := float(OS.get_environment("SHEET_SP")) if OS.get_environment("SHEET_SP") != "" else 4.0
	var i := 0
	for p in files:
		var res = load(p)
		var n: Node3D
		if res is PackedScene:
			n = res.instantiate()
		else:
			n = MeshInstance3D.new()
			n.mesh = res
		add_child(n)
		n.position = Vector3((i % cols) * sp, 0, (i / cols) * sp)
		var bb := _aabb(n, Transform3D.IDENTITY)
		print("%-28s size %s  pos %s" % [p.get_file(), bb.size, bb.position])
		var l := Label3D.new()
		l.text = p.get_file().get_basename()
		l.font_size = 48
		l.pixel_size = 0.004 * sp
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = n.position + Vector3(0, -0.3, sp * 0.4)
		add_child(l)
		i += 1
	var c := Camera3D.new()
	var w := cols * sp
	c.position = Vector3(w * 0.5, w * 0.75, w * 1.25)
	add_child(c)
	c.look_at(Vector3(w * 0.5, 0, w * 0.4))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.25, 0.27, 0.3)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(we)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("res://shots/sheet_%s.png" % dir)
	get_tree().quit()
