extends Node3D
## Visual effects: gunfire, tracers, shells, rockets, explosions, smoke, debris, markers.

const ProjectileScript = preload("res://scripts/projectile.gd")
const Models = preload("res://scripts/models.gd")

var _sphere: SphereMesh
var _box: BoxMesh
var _disc: CylinderMesh
var _glows := {}
const MAX_EMIT := 2.5          # #162: emission cap for explosion/muzzle materials
const MAX_LIGHTS := 6          # #162: at most this many flash OmniLights at once
var _live_lights := 0
var _quad: QuadMesh
var _tex := {}      # Job change #137: Kenney particle sprites (CC0), loaded once; missing = old sphere look


func _ready() -> void:
	_sphere = SphereMesh.new()
	_sphere.radius = 0.5
	_sphere.height = 1.0
	_sphere.radial_segments = 12
	_sphere.rings = 6
	_box = BoxMesh.new()
	_box.size = Vector3.ONE
	_quad = QuadMesh.new()
	_quad.size = Vector2.ONE
	for n in ["smoke_01", "smoke_05", "fire_01", "spark_04"]:
		var path := "res://assets/particles/%s.png" % n
		if ResourceLoader.exists(path):
			var t = load(path)
			if t is Texture2D:
				_tex[n] = t
	_disc = CylinderMesh.new()
	_disc.top_radius = 1.0
	_disc.bottom_radius = 1.0
	_disc.height = 0.02
	_disc.radial_segments = 24


## Art look = new: effects use ArtPalette colours (display only). Classic keeps the original colours.
func _pal(classic: Color, styled: Color) -> Color:
	return styled if Models.art_look() == "new" else classic


func _fade_mat(c: Color, emit: float) -> StandardMaterial3D:
	emit = minf(emit, MAX_EMIT)   # #162: cap so bloom cannot blow out
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = emit
	return m


func _glow(c: Color, emit: float) -> StandardMaterial3D:
	emit = minf(emit, MAX_EMIT)
	var key := "%s%s" % [c.to_html(), emit]
	if not _glows.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
		_glows[key] = m
	return _glows[key]


## Billboard sprite material for a particle texture (tinted by col, alpha fades with col.a).
func _sprite_mat(tex: Texture2D, c: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = c
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _mesh(mesh: Mesh, pos: Vector3, m: Material, scl: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = G.lifted(pos)
	mi.scale = Vector3.ONE * scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _light(pos: Vector3, col: Color, energy: float, rng: float, life: float) -> void:
	if _live_lights >= MAX_LIGHTS:
		return
	_live_lights += 1
	var l := OmniLight3D.new()
	l.shadow_enabled = false
	l.position = G.lifted(pos)
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, life)
	tw.tween_callback(func() -> void:
		_live_lights -= 1
		l.queue_free())


func _orient(dir: Vector3) -> Basis:
	var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.FORWARD
	return Basis.looking_at(dir, up)


# ---------------------------------------------------------------- weapons

func fire(weapon: String, from: Vector3, target, dmg: float, shooter) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		return
	var team: int = shooter.team if is_instance_valid(shooter) else -1
	var aim: Vector3 = target.center() + Vector3(G.grng.randf_range(-0.3, 0.3), G.grng.randf_range(-0.2, 0.2), G.grng.randf_range(-0.3, 0.3))   # gameplay: hit timing depends on it, so the seeded gameplay RNG (job #96b; was the unseeded global RNG)
	match weapon:
		"bullet", "sniper":
			_flash(from, 0.35)
			G.sfx.play("gun", from, -6.0)
			_tracer(from, aim)
			target.take_damage(dmg, weapon, shooter)
		"shell":
			_flash(from, 0.9)
			G.sfx.play("cannon", from, -2.0)
			puff(from, 0.6, _pal(Color(0.6, 0.6, 0.6, 0.5), Color(ArtPalette.STEEL_LIGHT, 0.5)), 0.7)
			_projectile(from, target, aim, 75.0, dmg, weapon, shooter, team, false)
		"mortar":
			_flash(from, 0.8)
			G.sfx.play("mortar", from, -4.0)
			puff(from, 0.7, _pal(Color(0.6, 0.6, 0.6, 0.5), Color(ArtPalette.STEEL_LIGHT, 0.5)), 0.8)
			var land: Vector3 = target.position + Vector3(G.grng.randf_range(-1.5, 1.5), 0.0, G.grng.randf_range(-1.5, 1.5))   # gameplay (landing spot): gameplay RNG G.grng
			_projectile(from, target, land, 0.0, dmg, weapon, shooter, team, false)
		"rocket":
			_flash(from, 0.5)
			G.sfx.play("rocket", from, -4.0)
			_projectile(from, target, aim, 30.0, dmg, weapon, shooter, team, true)


func _projectile(from: Vector3, target, aim: Vector3, spd: float, dmg: float, weapon: String, shooter, team: int, homing: bool) -> void:
	var p = ProjectileScript.new()
	p.position = from
	p.set_meta("from", from)
	p.add_to_group("projectiles")
	p.target = target
	p.aim = aim
	p.spd = spd
	p.dmg = dmg
	p.weapon = weapon
	p.shooter = shooter
	p.team = team
	p.homing = homing
	if weapon == "mortar":
		p.arc_from = from
		p.dur = clampf(from.distance_to(aim) / 22.0, 1.0, 3.0)
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if homing:
		mi.mesh = _box
		mi.scale = Vector3(0.18, 0.18, 0.7)
		mi.material_override = _glow(_pal(Color(1.0, 0.6, 0.3), ArtPalette.GLOW_ORANGE), 4.0)
	else:
		mi.mesh = _sphere
		mi.scale = Vector3.ONE * 0.3
		mi.material_override = _glow(_pal(Color(1.0, 0.8, 0.4), ArtPalette.GLOW_YELLOW), 6.0)
	p.add_child(mi)
	add_child(p)


func _flash(pos: Vector3, s: float) -> void:
	var mi := _mesh(_sphere, pos, _glow(_pal(Color(1.0, 0.85, 0.5), ArtPalette.GLOW_YELLOW), 8.0), s * 0.7)
	var tw := create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(mi.queue_free)
	_light(pos, _pal(Color(1.0, 0.8, 0.45), ArtPalette.GLOW_ORANGE), 2.5 * s + 1.0, 3.0 + 4.0 * s, 0.08)
	if _tex.has("spark_04"):
		var sm := _sprite_mat(_tex["spark_04"], _pal(Color(1.0, 0.85, 0.5, 1.0), Color(ArtPalette.GLOW_ORANGE, 1.0)), true)
		var si := _mesh(_quad, pos, sm, s * 1.6)
		var st := create_tween()
		st.tween_property(sm, "albedo_color:a", 0.0, 0.08)
		st.tween_callback(si.queue_free)


## Job change (guard feedback): a thin line from a guard to its target that fades out over `life` seconds.
func line_flash(a: Vector3, b: Vector3, col: Color, life: float) -> void:
	a = G.lifted(a)
	b = G.lifted(b)
	var m := _fade_mat(col, 2.0)
	var mi := _mesh(_box, Vector3.ZERO, m, 1.0)
	mi.position = (a + b) * 0.5 + Vector3(0.0, 0.3, 0.0)
	var len := a.distance_to(b)
	if len > 0.05:
		mi.basis = _orient(b - a) * Basis.from_scale(Vector3(0.05, 0.05, len))
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.tween_callback(mi.queue_free)


func _tracer(a: Vector3, b: Vector3) -> void:
	a = G.lifted(a)
	b = G.lifted(b)
	var m := _fade_mat(_pal(Color(1.0, 0.85, 0.4), ArtPalette.GLOW_YELLOW), 4.0)
	var mi := _mesh(_box, Vector3.ZERO, m, 1.0)
	mi.position = (a + b) * 0.5
	var len := a.distance_to(b)
	if len > 0.05:
		mi.basis = _orient(b - a) * Basis.from_scale(Vector3(0.06, 0.06, len))
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.09)
	tw.tween_callback(mi.queue_free)


# ---------------------------------------------------------------- explosions and smoke

func puff(pos: Vector3, size: float, col: Color, life: float) -> void:
	var m := _fade_mat(col, 0.0)
	var mi: MeshInstance3D
	if _tex.has("smoke_01"):
		m = _sprite_mat(_tex["smoke_01" if G.vis_rng.randf() < 0.5 else "smoke_05"], col, false)
		mi = _mesh(_quad, pos, m, size * 2.4)
		size *= 2.4
	else:
		mi = _mesh(_sphere, pos, m, size)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size * 2.6, life)
	tw.tween_property(mi, "position", mi.position + Vector3(G.vis_rng.randf_range(-0.5, 0.5), 1.6, G.vis_rng.randf_range(-0.5, 0.5)), life)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)


func explosion(pos: Vector3, s: float, big: bool) -> void:
	var m := _fade_mat(_pal(Color(1.0, 0.55, 0.15), ArtPalette.GLOW_ORANGE), 5.0)
	var mi := _mesh(_sphere, pos, m, 0.3 * s)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 3.0 * s, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(mi.queue_free)
	_light(pos + Vector3.UP, _pal(Color(1.0, 0.6, 0.25), ArtPalette.GLOW_ORANGE), 6.0 * s, 6.0 + 6.0 * s, 0.5)
	if _tex.has("fire_01"):
		var fm := _sprite_mat(_tex["fire_01"], _pal(Color(1.0, 0.7, 0.35, 1.0), Color(ArtPalette.GLOW_ORANGE, 1.0)), true)
		var fi := _mesh(_quad, pos + Vector3.UP * 0.6 * s, fm, 1.0 * s)
		var ft := create_tween().set_parallel(true)
		ft.tween_property(fi, "scale", Vector3.ONE * 4.5 * s, 0.4).set_ease(Tween.EASE_OUT)
		ft.tween_property(fm, "albedo_color:a", 0.0, 0.45)
		ft.chain().tween_callback(fi.queue_free)
	for i in int(2 + 3 * s):
		var off := Vector3(G.vis_rng.randf_range(-1, 1), G.vis_rng.randf_range(0, 1), G.vis_rng.randf_range(-1, 1)) * s
		puff(pos + off, 0.6 * s, _pal(Color(0.2, 0.19, 0.18, 0.7), Color(ArtPalette.STEEL_DARK, 0.7)), 1.2 + G.vis_rng.randf())
	G.sfx.play("boom" if big else "thud", pos, 0.0 if big else -5.0)
	if big:
		_debris(pos, s)
		scorch(Vector3(pos.x, 0.0, pos.z), 1.5 * s)
	if G.cam != null:
		G.cam.shake_at(pos, s)


func _debris(pos: Vector3, s: float) -> void:
	var p := CPUParticles3D.new()
	p.position = G.lifted(pos)
	p.amount = int(8 * s) + 6
	p.lifetime = 1.2
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 5.0 * s
	p.initial_velocity_max = 11.0 * s
	p.gravity = Vector3(0, -22, 0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.22 * s
	bm.material = _glow(_pal(Color(0.25, 0.2, 0.15), ArtPalette.ROCK_DARK), 0.3)
	p.mesh = bm
	add_child(p)
	p.emitting = true
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(p.queue_free)


func scorch(pos: Vector3, r: float) -> void:
	var m := _fade_mat(_pal(Color(0.05, 0.05, 0.04, 0.75), Color(ArtPalette.BURNT, 0.75)), 0.0)
	var mi := _mesh(_disc, Vector3(pos.x, 0.03, pos.z), m, 1.0)
	mi.scale = Vector3(r, 1.0, r)
	var tw := create_tween()
	tw.tween_interval(25.0)
	tw.tween_property(m, "albedo_color:a", 0.0, 4.0)
	tw.tween_callback(mi.queue_free)


func sparkle(pos: Vector3) -> void:
	var m := _fade_mat(_pal(Color(0.4, 1.0, 0.9, 0.9), Color(ArtPalette.GLOW_CYAN, 0.9)), 3.0)
	var start := pos + Vector3(G.vis_rng.randf_range(-0.6, 0.6), 0.8, G.vis_rng.randf_range(-0.6, 0.6))
	var mi := _mesh(_box, start, m, 0.18)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "position", mi.position + Vector3(0, 1.5, 0), 0.5)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(mi.queue_free)


func repair_spark(pos: Vector3) -> void:
	var m := _fade_mat(_pal(Color(1.0, 0.85, 0.3, 0.95), Color(ArtPalette.GLOW_ORANGE, 0.95)), 4.0)
	var start := pos + Vector3(G.vis_rng.randf_range(-0.8, 0.8), G.vis_rng.randf_range(0.0, 0.6), G.vis_rng.randf_range(-0.8, 0.8))
	var mi := _mesh(_box, start, m, 0.12)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "position", mi.position + Vector3(G.vis_rng.randf_range(-0.6, 0.6), 0.8, G.vis_rng.randf_range(-0.6, 0.6)), 0.35)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(mi.queue_free)


func marker(pos: Vector3, col: Color) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.8
	t.outer_radius = 1.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	var mi := _mesh(t, Vector3(pos.x, 0.1, pos.z), m, 1.6)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.3, 0.35)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(mi.queue_free)


## "+$N" that floats up where credits were delivered (display only; scaled by Game feel).
func money_float(pos: Vector3, amount: int) -> void:
	if G.Features.feel_scale() <= 0.0:
		return
	var l := Label3D.new()
	l.text = "+$%d" % amount
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.012
	l.font_size = 48
	l.modulate = _pal(Color(0.5, 1.0, 0.8), Color(ArtPalette.GLOW_CYAN))
	l.outline_size = 8
	l.position = pos + Vector3(0, 3.0, 0)
	add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 2.0, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9)
	tw.chain().tween_callback(l.queue_free)
