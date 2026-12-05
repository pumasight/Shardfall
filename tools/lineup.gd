extends Node3D
# Shardfall - GPL-3.0-or-later
## Dev tool: one picture of a few buildings side by side (classic vs new look, turret heads turned).
## Run (windowed, closes itself): godot --path . res://tools/lineup.tscn  -> user://lineup.png

const Models = preload("res://scripts/models.gd")


func _ready() -> void:
	if load("res://scripts/display_guard.gd").refuse_on_main_display(get_tree(), true):
		return
	DisplayServer.window_set_title("TEST - lineup")
	var items := [["classic", "turret", 0.0], ["new", "turret", 0.0], ["new", "turret", 1.6], ["classic", "bunker", 0.0], ["new", "bunker", 0.0], ["new", "bunker", -1.2]]
	var x := 0.0
	for it in items:
		Models.look_override = it[0]
		var h := Node3D.new()
		add_child(h)
		h.position = Vector3(x, 0, 0)
		var parts: Dictionary = Models.build_building(h, it[1], Color(0.3, 0.55, 1.0))
		if parts.get("head") != null:
			parts["head"].rotation.y = it[2]
		x += 4.0
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(10, 9, 14)
	cam.look_at(Vector3(10, 1.5, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.35, 0.3, 0.25)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	add_child(we)
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("user://lineup.png")
	get_tree().quit()
