# Shardfall - GPL-3.0-or-later
# Dev tool: renders the generated ArtKit pieces next to their classic versions and saves a PNG.
# Run (on Xvfb, window title starts with TEST): godot --path . res://tools/artgen/pieces.tscn
# Env: OUT=path.png (default user://pieces.png).
extends Node3D


func _ready() -> void:
	if load("res://scripts/display_guard.gd").refuse_on_main_display(get_tree(), true):
		return
	DisplayServer.window_set_title("TEST - artgen pieces")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = ArtPalette.SAND_DARK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.68, 0.64)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	add_child(sun)
	if OS.get_environment("SET") == "props":
		_props()
		return
	# Row 0 classic (box crystals, cone tree), row 1 new.
	for i in 3:
		_shard(Vector3(-6 + i * 1.6, 0, 0), null)
		_shard(Vector3(-6 + i * 1.6, 0, 3.2), ArtKit.shard_mesh(i))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.5
	cone.height = 4.5
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.2, 0.45, 0.2)
	for v in 2:
		_inst(cone, cm, Vector3(2 + v * 4, 2.25, 0))
		_inst(ArtKit.tree_mesh(v), ArtKit.vertex_material(), Vector3(2 + v * 4, 2.25, 3.2 + 1.5))
	var cam := Camera3D.new()
	cam.position = Vector3(2, 6, 12)
	add_child(cam)
	cam.look_at(Vector3(1, 1.2, 1.5))
	await get_tree().create_timer(1.0).timeout
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://pieces.png"
	get_viewport().get_texture().get_image().save_png(out)
	print("pieces saved ", out, " tris shard0=", ArtKit.shard_mesh(0).surface_get_array_len(0) / 3, " tree0=", ArtKit.tree_mesh(0).surface_get_array_len(0) / 3)
	get_tree().quit()


func _shard(pos: Vector3, mesh: Mesh) -> void:
	if mesh == null:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.35, 1.0, 0.35)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.15, 0.8, 0.75)
		m.emission_enabled = true
		m.emission = Color(0.2, 0.9, 0.8)
		_inst(bm, m, pos + Vector3(0, 0.5, 0))
	else:
		_inst(mesh, ArtKit.crystal_material(), pos)


func _inst(mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


## Step 4c sheet: rubble heap, bridge/ferry deck, mine marker (classic boxes behind, new in front).
func _props() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 5, 10)
	add_child(cam)
	cam.look_at(Vector3(0, 0, 0.5))
	var old := StandardMaterial3D.new()
	old.albedo_color = Color(0.45, 0.32, 0.18)
	var ob := BoxMesh.new()
	ob.size = Vector3(2.2, 0.25, 4.0)
	_inst(ob, old, Vector3(-4, 0, -2))
	_inst(ArtKit.deck_mesh(2.2, 4.0), ArtKit.vertex_material(), Vector3(-4, 0, 2))
	for i in 5:
		var sz := Vector3(0.5 + 0.2 * i, 0.3 + 0.1 * i, 0.9)
		var col := ArtPalette.STEEL_MID.lerp(ArtPalette.ROCK, 0.6 if i % 2 == 0 else 0.2)
		_inst(ArtKit.chunk_mesh(sz, i, col), ArtKit.vertex_material(), Vector3(-0.5 + i * 1.0, 0, 1.0 + (i % 2)))
	_inst(ArtKit.crate_mesh(), ArtKit.vertex_material(), Vector3(-1.5, 0, 3.8))
	_inst(ArtKit.barrel_mesh(), ArtKit.vertex_material(), Vector3(0, 0, 3.8))
	_inst(ArtKit.antenna_mesh(), ArtKit.vertex_material(), Vector3(1.5, 0, 3.8))
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.04
	var om := StandardMaterial3D.new()
	om.albedo_color = Color(0.9, 0.3, 0.1)
	_inst(cyl, om, Vector3(5, 0.05, -1))
	_inst(ArtKit.mine_mesh(), ArtKit.vertex_material(), Vector3(5, 0.05, 2))
	await get_tree().create_timer(1.0).timeout
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "user://props.png"
	get_viewport().get_texture().get_image().save_png(out)
	print("props saved ", out)
	get_tree().quit()
