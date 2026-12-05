# Shardfall - GPL-3.0-or-later
## Job change #144: river beauty. Display only: a flowing river surface, one tall waterfall out of the corner mountain (scripts/river_scenery.gd draws the mountain, lake and pond).
## Nothing here touches the path grid, G.water, the seeded RNG, saves or replays (the river cells are
## decided in main.gd `_make_river` exactly as before). Mode "off" keeps the old flat blue quads.
extends RefCounted

const Models = preload("res://scripts/models.gd")

const MODES := ["full", "simple", "off"]
const FALL_T := -56        # waterfall line: river cells with x+y-N below this sit on a DROP-high ledge (#150: in the corner mountain)
const SPRING_T := -80      # the river is drawn from here on (x+y-N); nearer the corner it is inside the mountain
const DROP := 5.5          # #150: a tall fall, clearly visible from the default camera
const RIVER_BEND_DEFAULT := 20.0   # same as main.gd RIVER_BEND

const SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;   // unshaded: lit water blew out to white in sunlight
uniform vec4 deep_col : source_color = vec4(0.10, 0.38, 0.58, 1.0);
uniform vec4 shallow_col : source_color = vec4(0.20, 0.55, 0.72, 1.0);
uniform vec4 sky_col : source_color = vec4(0.62, 0.78, 0.95, 1.0);
uniform float speed = 1.0;      // 0 = frozen (simple mode)
uniform float alpha = 0.92;
uniform bool round_mode = false; // lake: a wobbly-rimmed disc (stretched to an ellipse by the mesh) with a foam rim
uniform vec2 flow_dir = vec2(0.7071, 0.7071); // lake/pond: the current
varying vec3 wpos;
varying vec4 cd;                 // river cells: flow.xy, land-sides bits, fall-foam
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 f = round_mode ? normalize(flow_dir) : (length(cd.xy) > 0.01 ? normalize(cd.xy) : vec2(0.0, 1.0));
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
		vec2 uc = UV - vec2(0.5);
		float r = length(uc);
		float ang = atan(uc.y, uc.x);
		float lim = 0.475 + 0.016 * sin(ang * 3.0 + 1.0) + 0.011 * sin(ang * 7.0 + 0.5);   // an irregular shoreline
		if (r > lim) { discard; }
		foam = smoothstep(lim - 0.09 - wob * 0.03, lim, r);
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


static func make_mat(round_mode: bool, animate: bool) -> ShaderMaterial:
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
	plane.material = make_mat(false, animate)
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
		var below_fall := t >= FALL_T and t < FALL_T + 6.0   # plunge pool: foam fading out downstream
		var h := (DROP + 0.02) if up else 0.04
		var foam_w := 0.0
		if below_fall:
			foam_w = clampf(1.0 - (t - FALL_T) / 6.0, 0.0, 1.0)
		elif t >= SPRING_T and t < SPRING_T + 2.0:
			foam_w = 0.7    # the spring bubbles out of the rock
		if t < SPRING_T:   # inside the mountain: nothing to draw
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, G.cell_center(c) + Vector3(0, h, 0)))
		mm.set_instance_custom_data(i, Color(flow.x, flow.y, float(bits), foam_w))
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
		info["fall_height"] = DROP
		if animate:
			var ext := Vector3(minf(2.0 + falls.size() * 0.45, 8.0), 0.2, 1.6)
			puffs(root, mid + Vector3(0.9, -DROP * 0.5 + 0.2, 0.9), ext, 46, 3.2, 1.3, 0.38)   # spray off the plunge pool
			puffs(root, mid + Vector3(1.8, -DROP * 0.5 + 0.1, 1.8), ext * 1.6, 22, 5.5, 0.35, 0.2)   # a gentle low fog over it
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


## A burst of soft puffs (spray or fog) along the fall line (the river runs along the diagonal: the fall line is the other).
static func puffs(root: Node3D, pos: Vector3, extents: Vector3, amount: int, size: float, rise: float, alpha: float) -> void:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _puff()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = Color(0.92, 0.96, 1.0, 1.0)
	quad.material = sm
	p.mesh = quad
	p.amount = amount
	p.lifetime = 2.8
	p.preprocess = 2.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.rotation_degrees = Vector3(0, 45, 0)
	p.position = pos
	p.direction = Vector3(0, 1, 0)
	p.spread = 30.0
	p.initial_velocity_min = rise * 0.4
	p.initial_velocity_max = rise
	p.gravity = Vector3(0, 0.1, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.25, Color(1, 1, 1, alpha))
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
	ap.volume_db = -8.0
	ap.unit_size = 22.0
	ap.max_distance = 160.0
	ap.autoplay = true
	root.add_child(ap)
