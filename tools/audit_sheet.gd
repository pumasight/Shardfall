extends Node3D
# Shardfall - GPL-3.0-or-later
## Dev tool (#155 step 1): contact sheet of every unit and building, classic row above new row.
## Run: tools/offscreen.sh godot --path . res://tools/audit_sheet.tscn   (SHEET=units|buildings)
## Writes user://audit-<SHEET>.png (copy it into reports/style/).

const Models = preload("res://scripts/models.gd")
const TC := Color(0.3, 0.55, 1.0)


func _ready() -> void:
	if load("res://scripts/display_guard.gd").refuse_on_main_display(get_tree(), true):
		return
	DisplayServer.window_set_title("TEST - audit sheet")
	var which := OS.get_environment("SHEET")
	if which == "":
		which = "units"
	var kinds: Array = G.UNIT_ORDER.duplicate() if which == "units" else G.BUILD_ORDER.duplicate()
	var page := int(OS.get_environment("PAGE")) if OS.get_environment("PAGE") != "" else 0
	var per := 7   # 7 per sheet so nothing is cropped; run PAGE=0,1,2...
	kinds = kinds.slice(page * per, page * per + per)
	if kinds.is_empty():
		get_tree().quit()
		return
	var gap := 5.0 if which == "units" else 11.0 if which == "units" else 11.0
	var rows := ["classic", "new"]
	for ri in rows.size():
		for i in kinds.size():
			Models.look_override = rows[ri]
			var h := Node3D.new()
			add_child(h)
			h.position = Vector3(i * gap, 0, ri * gap * 0.9)
			if which == "units":
				Models.build_unit(h, kinds[i], TC)
			else:
				Models.build_building(h, kinds[i], TC)
			if ri == 0:
				var l := Label3D.new()
				l.text = kinds[i]
				l.font_size = 48
				l.pixel_size = 0.012
				l.position = Vector3(i * gap, 0.1, -gap * 0.42)
				l.rotation.x = -1.2
				l.modulate = Color.WHITE
				add_child(l)
	var w := (kinds.size() - 1) * gap
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = w + gap * 1.5
	cam.position = Vector3(w * 0.5, 40, gap * 0.45 + 14)
	cam.look_at(Vector3(w * 0.5, 0, gap * 0.45), Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.36, 0.3, 0.24)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	add_child(we)
	for i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("user://audit-%s-%d.png" % [which, page])
	get_tree().quit()
