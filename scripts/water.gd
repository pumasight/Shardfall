# Shardfall - GPL-3.0-or-later
## Job change #144: river beauty. Display only: a flowing river surface, one waterfall, up to two small lakes.
## Nothing here touches the path grid, G.water, the seeded RNG, saves or replays (the river cells are
## decided in main.gd `_make_river` exactly as before). Mode "off" keeps the old flat blue quads.
extends RefCounted

const Models = preload("res://scripts/models.gd")

const MODES := ["full", "simple", "off"]
const FALL_T := -30        # waterfall line: river cells with x+y-N below this sit on a 0.9 m ledge
const DROP := 0.9
const POND_R := 4.0        # lake radius in cells
const POND_SAND := 1.3     # sand rim, as a multiple of the lake radius

const SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;   // unshaded: lit water blew out to white in sunlight
uniform vec4 deep_col : source_color = vec4(0.10, 0.38, 0.58, 1.0);
uniform vec4 shallow_col : source_color = vec4(0.20, 0.55, 0.72, 1.0);
uniform vec4 sky_col : source_color = vec4(0.62, 0.78, 0.95, 1.0);
uniform float speed = 1.0;      // 0 = frozen (simple mode)
uniform float alpha = 0.92;
uniform bool round_mode = false; // lake: a disc with a foam rim
varying vec3 wpos;
varying vec4 cd;                 // river cells: flow.xy, land-sides bits, fall-foam
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 f = length(cd.xy) > 0.01 ? normalize(cd.xy) : vec2(0.0, 1.0);
	vec2 q = vec2(-f.y, f.x);
	float a = dot(wpos.xz, f);
	float b = dot(wpos.xz, q);
	float t = TIME * speed;
	float ph1 = a * 0.8 - t * 2.2 + sin(b * 0.6 + t * 0.3) * 1.5;
	float ph2 = a * 1.7 - t * 3.6 + b * 0.9;
	vec2 g = f * (cos(ph1) * 0.08 + cos(ph2) * 0.07) + q * (cos(ph2) * 0.04);
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_col.rgb, shallow_col.rgb, 0.5 + 0.5 * sin(ph1));
	col = mix(col, sky_col.rgb, fres * 0.4);
	float foam = 0.0;
	float wob = 0.5 + 0.5 * sin(a * 2.1 - t * 1.2) * sin(b * 3.0 + t * 0.7);
	if (round_mode) {
		float r = length(UV - vec2(0.5));
		if (r > 0.5) { discard; }
		foam = smoothstep(0.38 - wob * 0.04, 0.5, r);
	} else {
		int bits = int(cd.z + 0.5);
		vec4 de = vec4(UV.y, 1.0 - UV.x, 1.0 - UV.y, UV.x);   // distance to the -z, +x, +z, -x edges
		if ((bits & 1) != 0) { foam = max(foam, 1.0 - smoothstep(0.0, 0.32 + wob * 0.12, de.x)); }
		if ((bits & 2) != 0) { foam = max(foam, 1.0 - smoothstep(0.0, 0.32 + wob * 0.12, de.y)); }
		if ((bits & 4) != 0) { foam = max(foam, 1.0 - smoothstep(0.0, 0.32 + wob * 0.12, de.z)); }
		if ((bits & 8) != 0) { foam = max(foam, 1.0 - smoothstep(0.0, 0.32 + wob * 0.12, de.w)); }
		foam = max(foam, cd.w * (0.45 + 0.4 * wob));
	}
	col += vec3(0.30) * smoothstep(0.90, 1.0, cos(ph2) * cos(ph1 * 0.7));   // little glints on the ripple crests
	ALBEDO = mix(col, vec3(0.92, 0.96, 1.0), foam * 0.75);
	ALPHA = clamp(alpha + foam * 0.14, 0.0, 1.0);
}
"""

const FALL_SHADER := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
uniform float speed = 1.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float u = wpos.x + wpos.z;
	float v = wpos.y * 5.0 + TIME * speed * 3.5;
	float s = 0.5 + 0.5 * sin(u * 7.0 + sin(u * 2.3) * 2.0 + sin(v) * 0.6);
	float s2 = 0.5 + 0.5 * sin(u * 13.0 + 1.7 + sin(v * 1.3 + u));
	float streak = smoothstep(0.25, 0.9, s * 0.65 + s2 * 0.45);
	ALBEDO = mix(vec3(0.55, 0.78, 0.92), vec3(0.97, 0.99, 1.0), streak);
	ALPHA = 0.5 + 0.4 * streak;
}
"""


static func mode() -> String:
	var e := OS.get_environment("SHARDFALL_WATER")
	if e in MODES:
		return e
	var v := str(load_mode_pref())
	return v if v in MODES else "full"


static func load_mode_pref() -> String:
	return str(preload("res://scripts/features.gd").load_state().get("water_mode", "full"))


static func set_mode_pref(v: String) -> void:
	var F = preload("res://scripts/features.gd")
	var d: Dictionary = F.load_state()
	d["water_mode"] = v
	F.save_state(d)


static func next_mode(cur: String) -> String:
	var i := MODES.find(cur)
	return MODES[(i + 1) % MODES.size()]


## Centreline shift of the river at map position t = x+y-N (must match main.gd `_make_river`).
static func centre(t: float, bend: float) -> float:
	return bend * exp(-pow(t / 22.0, 2.0))


static func _mat(round_mode: bool, animate: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("speed", 1.0 if animate else 0.0)
	m.set_shader_parameter("round_mode", round_mode)
	return m


## The river surface. `cells` = water cells (Vector2i), `n` = grid size, `bend` = RIVER_BEND of main.gd.
## Returns a Dictionary describing what was built (for the test): {"mode", "cells", "fall_cells", "fall_pos"}.
static func river(root: Node3D, cells: Array, n: int, bend: float) -> Dictionary:
	var md := mode()
	var info := {"mode": md, "cells": cells.size(), "fall_cells": 0, "fall_pos": Vector3.ZERO, "ponds": []}
	if md == "off":
		var old := Models.mat(Color(0.12, 0.34, 0.55), 0.1, 0.25)
		var quad := BoxMesh.new()
		quad.size = Vector3(G.CELL, 0.05, G.CELL)
		quad.material = old
		var omm := MultiMesh.new()
		omm.transform_format = MultiMesh.TRANSFORM_3D
		omm.mesh = quad
		omm.instance_count = cells.size()
		for i in cells.size():
			omm.set_instance_transform(i, Transform3D(Basis.IDENTITY, G.cell_center(cells[i]) + Vector3(0, 0.04, 0)))
		var omi := MultiMeshInstance3D.new()
		omi.multimesh = omm
		root.add_child(omi)
		return info
	var animate := md == "full"
	var set := {}
	for c in cells:
		set[c] = true
	var plane := PlaneMesh.new()
	plane.size = Vector2(G.CELL, G.CELL)
	plane.material = _mat(false, animate)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = plane
	mm.instance_count = cells.size()
	var ledge: Array = []
	var falls: Array = []   # [position, rotation_y]
	for i in cells.size():
		var c: Vector2i = cells[i]
		var t := float(c.x + c.y - n)
		var d := centre(t, bend)
		var dd := d * (-2.0 * t / (22.0 * 22.0))      # d'(t): the centreline slope
		var flow := Vector2((1.0 + dd) * 0.5, (1.0 - dd) * 0.5).normalized()
		var bits := 0
		if not set.has(c + Vector2i(0, -1)): bits |= 1
		if not set.has(c + Vector2i(1, 0)): bits |= 2
		if not set.has(c + Vector2i(0, 1)): bits |= 4
		if not set.has(c + Vector2i(-1, 0)): bits |= 8
		var up := t < FALL_T
		var below_fall := t >= FALL_T and t < FALL_T + 3.0
		var h := (DROP + 0.02) if up else 0.04
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, G.cell_center(c) + Vector3(0, h, 0)))
		mm.set_instance_custom_data(i, Color(flow.x, flow.y, float(bits), 1.0 if below_fall else 0.0))
		if up:
			ledge.append(c)
			var p := G.cell_center(c)
			if set.has(c + Vector2i(1, 0)) and float(c.x + 1 + c.y - n) >= FALL_T:
				falls.append([p + Vector3(G.CELL * 0.5 + 0.03, DROP * 0.5 + 0.04, 0), PI * 0.5])
			if set.has(c + Vector2i(0, 1)) and float(c.x + c.y + 1 - n) >= FALL_T:
				falls.append([p + Vector3(0, DROP * 0.5 + 0.04, G.CELL * 0.5 + 0.03), 0.0])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# The ledge: a rock block under each upstream cell, so the water sits 0.9 m higher than the lower river.
	if not ledge.is_empty():
		var box := BoxMesh.new()
		box.size = Vector3(G.CELL, DROP, G.CELL)
		box.material = Models.mat(Color(0.34, 0.31, 0.27), 0.0, 0.95)
		var bm := MultiMesh.new()
		bm.transform_format = MultiMesh.TRANSFORM_3D
		bm.mesh = box
		bm.instance_count = ledge.size()
		for i in ledge.size():
			bm.set_instance_transform(i, Transform3D(Basis.IDENTITY, G.cell_center(ledge[i]) + Vector3(0, DROP * 0.5, 0)))
		var bmi := MultiMeshInstance3D.new()
		bmi.multimesh = bm
		root.add_child(bmi)
	if not falls.is_empty():
		var qm := QuadMesh.new()
		qm.size = Vector2(G.CELL, DROP)
		var fsh := Shader.new()
		fsh.code = FALL_SHADER
		var fmat := ShaderMaterial.new()
		fmat.shader = fsh
		fmat.set_shader_parameter("speed", 1.0 if animate else 0.0)
		qm.material = fmat
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.mesh = qm
		fm.instance_count = falls.size()
		var mid := Vector3.ZERO
		for i in falls.size():
			fm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, falls[i][1]), falls[i][0]))
			mid += falls[i][0]
		mid /= falls.size()
		var fmi := MultiMeshInstance3D.new()
		fmi.multimesh = fm
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fmi)
		info["fall_cells"] = falls.size()
		info["fall_pos"] = mid
		if animate:
			_spray(root, mid, falls.size())
			_sound(root, mid)
	return info


## A soft round puff made in code (the Kenney smoke sprites are opaque light-on-black, so they do not fit as mist).
static func _puff() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


static func _spray(root: Node3D, pos: Vector3, faces: int) -> void:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.8, 1.8)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _puff()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = Color(0.9, 0.95, 1.0, 1.0)
	quad.material = sm
	p.mesh = quad
	p.amount = 28
	p.lifetime = 2.4
	p.preprocess = 2.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(minf(2.0 + faces * 0.45, 7.0), 0.15, 1.3)
	p.rotation_degrees = Vector3(0, 45, 0)     # the river runs along the diagonal: the fall line is the other diagonal
	p.position = pos + Vector3(0.6, 0.15, 0.6)  # spray settles on the lower side of the fall
	p.direction = Vector3(0, 1, 0)
	p.spread = 30.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, 0.15, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.25, Color(1, 1, 1, 0.3))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p)


## A quiet looping rush of water: filtered noise made here (no audio file needed), louder when the camera is near.
static func _sound(root: Node3D, pos: Vector3) -> void:
	var rate := 22050
	var count := rate * 3
	var rng := RandomNumberGenerator.new()    # its own RNG: never the game's
	rng.seed = 144
	var raw := PackedFloat32Array()
	raw.resize(count)
	var lp := 0.0
	var lp2 := 0.0
	for i in count:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.22
		lp2 += (lp - lp2) * 0.35
		raw[i] = lp2
	var fade := rate / 5
	for i in fade:   # cross-fade the end into the start so the loop has no click
		var k := float(i) / float(fade)
		raw[count - fade + i] = raw[count - fade + i] * (1.0 - k) + raw[i] * k
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(raw[i] * 2.4, -1.0, 1.0) * 12000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = count - fade
	var ap := AudioStreamPlayer3D.new()
	ap.stream = w
	ap.position = pos
	ap.volume_db = -12.0
	ap.unit_size = 25.0
	ap.max_distance = 160.0
	ap.autoplay = true
	root.add_child(ap)


## Pick up to two mirrored lake sites in solid forest, away from bases and crystal fields, and draw them.
## `dry` = Callable(cell) -> bool "this cell is plain forest". Returns [{pos: Vector3, r: float}, ...].
static func ponds(root: Node3D, n: int, bases: Array, fields: Array, forest_cell: Callable, hide_tree: Callable) -> Array:
	var md := mode()
	if md == "off":
		return []
	var best := Vector2i(-1, -1)
	var best_score := 1e9
	var need := POND_R * POND_SAND + 1.5
	for y in range(8, n - 8, 2):
		for x in range(8, n - 8, 2):
			var c := Vector2i(x, y)
			var mc := Vector2i(n - 1 - x, n - 1 - y)
			var riv := absf(float(x - y)) * 0.7071   # distance to the diagonal, in cells
			if riv < 9.0 or riv > 24.0:
				continue
			if x + y > n + 80 or x + y < n - 80:
				continue
			var ok := true
			for b in bases + fields:
				if Vector2(c).distance_to(Vector2(b)) < 16.0 or Vector2(mc).distance_to(Vector2(b)) < 16.0:
					ok = false
					break
			if not ok:
				continue
			var ri := int(ceil(need))
			for dy in range(-ri, ri + 1):
				for dx in range(-ri, ri + 1):
					if dx * dx + dy * dy <= need * need:
						if not forest_cell.call(c + Vector2i(dx, dy)) or not forest_cell.call(mc + Vector2i(dx, dy)):
							ok = false
							break
				if not ok:
					break
			if not ok:
				continue
			var score := absf(riv - 13.0) + absf(float(x + y - n)) * 0.05 + (0.0 if x < y else 100.0)
			if score < best_score:
				best_score = score
				best = c
	var made: Array = []
	if best.x < 0:
		return made
	for c in [best, Vector2i(n - 1 - best.x, n - 1 - best.y)]:
		made.append(_pond(root, c, md == "full", hide_tree))
	return made


static func _pond(root: Node3D, c: Vector2i, animate: bool, hide_tree: Callable) -> Dictionary:
	var centre_p := G.cell_center(c)
	var r := POND_R * G.CELL
	var sand := CylinderMesh.new()
	sand.top_radius = r * POND_SAND
	sand.bottom_radius = r * POND_SAND
	sand.height = 0.04
	sand.material = Models.mat(Color(0.62, 0.55, 0.38), 0.0, 1.0)
	var si := MeshInstance3D.new()
	si.mesh = sand
	si.position = centre_p + Vector3(0, 0.03, 0)
	root.add_child(si)
	var plane := PlaneMesh.new()
	plane.size = Vector2(r * 2.0, r * 2.0)
	plane.material = _mat(true, animate)
	var wi := MeshInstance3D.new()
	wi.mesh = plane
	wi.position = centre_p + Vector3(0, 0.07, 0)
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wi)
	# Reeds around the rim (thin dark-green cones), a fixed pattern from the cell (no RNG).
	var reed := CylinderMesh.new()
	reed.top_radius = 0.0
	reed.bottom_radius = 0.07
	reed.height = 1.1
	reed.material = Models.mat(Color(0.30, 0.42, 0.18), 0.0, 0.9)
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	rm.mesh = reed
	rm.instance_count = 26
	for i in 26:
		var ang := float(i) * 2.399 + float(c.x * 7 + c.y * 3)
		var rr := r * (1.0 + 0.1 * float(i % 4))
		var s := 0.7 + 0.1 * float((i * 5) % 6)
		rm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, s, 1)), centre_p + Vector3(cos(ang) * rr, 0.55 * s, sin(ang) * rr)))
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = rm
	root.add_child(rmi)
	hide_tree.call(centre_p, r * POND_SAND)
	return {"cell": c, "pos": centre_p, "r": r}
