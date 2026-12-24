# Shardfall - GPL-3.0-or-later
# Building the world: lighting, ground, map, rivers, forest, bases, spawning units and buildings. (layer of the main scene script, see docs/ARCHITECTURE.md)
extends "res://scripts/game/game_state.gd"

func _make_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.3, 0.45, 0.68)
	psm.sky_horizon_color = Color(0.72, 0.7, 0.64)
	psm.ground_horizon_color = Color(0.5, 0.48, 0.42)
	psm.ground_bottom_color = Color(0.2, 0.2, 0.18)
	sky.sky_material = psm
	# Art look "new": a real photographed sky (CC0 panorama); classic keeps the plain gradient.
	if Models.art_look() == "new":
		var pano = load("res://assets/sky/sky_day.hdr")
		if pano is Texture2D:
			var pm := PanoramaSkyMaterial.new()
			pm.panorama = pano
			sky.sky_material = pm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	# Job visual: mild depth fog so far-off ground fades into the sky colour.
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.7, 0.64)
	if Models.art_look() == "new":   # #155 step 6: haze graded to the palette (worn steel mixed with sand)
		env.fog_light_color = ArtPalette.STEEL_WORN.lerp(ArtPalette.SAND, 0.4)
	env.fog_density = 0.0015
	env.fog_aerial_perspective = 0.3
	env.glow_enabled = G.Features.on("glow")   # #162: F4 switch, default on
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.6   # only really bright things bloom
	env.glow_hdr_luminance_cap = 4.0   # clamp, so one bright pixel cannot flood the screen
	env.ssao_enabled = true
	sky_env = env
	G.Display.live_env = env   # Job change #140: brightness/contrast (display only)
	G.Display.live_look = Models.art_look()
	G.Display.apply_live()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 170.0
	add_child(sun)
	sky_sun = sun


func _make_ground() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(G.MAP + 80.0, G.MAP + 80.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)
	var m := StandardMaterial3D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = 0.015
	var grad := Gradient.new()
	grad.set_color(0, Color(0.27, 0.31, 0.18))
	grad.set_color(1, Color(0.47, 0.42, 0.29))
	var nt := NoiseTexture2D.new()
	nt.noise = fn
	nt.seamless = true
	nt.width = 512
	nt.height = 512
	nt.color_ramp = grad
	m.albedo_texture = nt
	var nn := NoiseTexture2D.new()
	var fn2 := FastNoiseLite.new()
	fn2.frequency = 0.05
	nn.noise = fn2
	nn.seamless = true
	nn.as_normal_map = true
	nn.bump_strength = 3.0
	m.normal_enabled = true
	m.normal_texture = nn
	m.uv1_scale = Vector3(5.0, 5.0, 1.0)
	m.roughness = 0.95
	var desert: Material = _desert_ground_material() if Models.art_look() == "new" else null
	mi.material_override = desert if desert != null else m   # classic noise ground is the fallback
	add_child(mi)
	# Darker strip outside the playable area.
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color(0.0, 0.0, 0.0, 0.45)
	edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var w := 40.0
	for r in [Rect2(-w, -w, G.MAP + 2 * w, w), Rect2(-w, G.MAP, G.MAP + 2 * w, w), Rect2(-w, 0, w, G.MAP), Rect2(G.MAP, 0, w, G.MAP)]:
		var bm := BoxMesh.new()
		bm.size = Vector3(r.size.x, 0.02, r.size.y)
		var b := MeshInstance3D.new()
		b.mesh = bm
		b.material_override = edge
		b.position = Vector3(r.position.x + r.size.x * 0.5, 0.02, r.position.y + r.size.y * 0.5)
		add_child(b)


## Art look "new" only: sand photo-texture (ambientCG, CC0) through an anti-tiling shader.
func _desert_ground_material() -> Material:
	var sh: Shader = load("res://assets/ground/ground.gdshader")
	var tex_color = load("res://assets/ground/sand_color.jpg")
	var tex_normal = load("res://assets/ground/sand_normal.jpg")
	var tex_rough = load("res://assets/ground/sand_rough.jpg")
	if sh == null or tex_color == null or tex_normal == null or tex_rough == null:
		return null
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("albedo_tex", tex_color)
	sm.set_shader_parameter("normal_tex", tex_normal)
	sm.set_shader_parameter("rough_tex", tex_rough)
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	var nt := NoiseTexture2D.new()
	nt.noise = fn
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	sm.set_shader_parameter("mix_noise", nt)
	# #155 step 6: ground tint comes from the palette sand (brightened a little for the pale photo texture)
	var t: Color = ArtPalette.SAND * 1.35
	sm.set_shader_parameter("tint", Vector3(minf(t.r, 1.0), minf(t.g, 1.0), minf(t.b, 1.0)))
	return sm


func _make_map() -> void:
	var fields: Array = [Vector2(65, 147), Vector2(41, 101), Vector2(113, 167)]
	var all_fields: Array = [Vector2(96, 96)]
	for f in fields:
		all_fields.append(f)
		all_fields.append(Vector2(G.MAP, G.MAP) - f)
	# Rocks and woods, placed in mirrored pairs so both sides are fair.
	var placed := 0
	var tries := 0
	# Forest map: from the env var (testing) or a campaign level with "map": "forest".
	var forest_map: bool = MapChoice.forest(level.is_empty())   # #143 (#149: a mission's own forest comes from MapChoice too)
	if forest_map:
		_make_forest(fields)
		placed = 15
	while placed < 15 and tries < 600:
		tries += 1
		var p := Vector2(rng.randf_range(10.0, G.MAP - 10.0), rng.randf_range(10.0, G.MAP - 10.0))
		if p.distance_to(PLAYER_BASE) < 36.0 or p.distance_to(ENEMY_BASE) < 36.0:
			continue
		if p.distance_to(Vector2(G.MAP, G.MAP) * 0.5) < 14.0:
			continue
		var near_field := false
		for f in all_fields:
			if p.distance_to(f) < 15.0:
				near_field = true
		if near_field:
			continue
		var is_rock := rng.randf() < 0.55
		var shape := _cluster_shape(rng.randi_range(4, 10))
		_cluster(G.cell_of(Vector3(p.x, 0, p.y)), shape, is_rock, false)
		_cluster(G.cell_of(Vector3(G.MAP - p.x, 0, G.MAP - p.y)), shape, is_rock, true)
		placed += 1
	# Mirrored pairs get the exact same crystal layout (cell-for-cell) so income is team-neutral.
	_field(all_fields[0], 18)
	for i in range(1, all_fields.size() - 1, 2):
		var layout: Array = _field(all_fields[i], 12)
		_field(all_fields[i + 1], 12, layout)
	# Change #57 step 1: one high-ground plateau with a single ramp per harvest area.
	# On by default (feature "highground"); SHARDFALL_HILLS=0 turns the plateaus off for a run.
	if G.Features.on("highground") and OS.get_environment("SHARDFALL_HILLS") != "0":
		var field_cells: Array = []
		for f in all_fields:
			field_cells.append(G.cell_of(Vector3(f.x, 0, f.y)))
		var base_cells: Array = [G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)), G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))]
		G.hills = Hills.make(field_cells, base_cells, rng)
		_clear_hill_scenery()
		if _relief_on():
			Hills.draw_relief(self, G.hills)
			G.relief = true
			add_child(Lift.new())
		else:
			Hills.draw(self, G.hills)

	if forest_map and MapChoice.river(level.is_empty()):
		_make_ponds(all_fields)


## Change #103: raised plateaus, chosen in Options. SHARDFALL_RELIEF=0 forces the flat look for one run.
func _relief_on() -> bool:
	return G.Features.terrain_look() == "3d" and OS.get_environment("SHARDFALL_RELIEF") != "0"


## Change #103: a plateau rewrites its cells (top and ramp walkable, ring a cliff), so the rocks and trees
## drawn there earlier would be wrong, or buried in the relief. Drawing only; the cells are already set.
func _clear_hill_scenery() -> void:
	for p in G.hills:
		for c in p["top"] + p["ramp"] + p["ring"]:
			if scenery_nodes.has(c):
				scenery_nodes[c].queue_free()
				scenery_nodes.erase(c)
				scenery_kind.erase(c)
				obstacle_cells.erase(c)
			if G.tree_mm != null and G.tree_idx.has(c):
				G.tree_mm.set_instance_transform(G.tree_idx[c], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


## Change #47: SHARDFALL_MAP=forest. Every cell that is not a road or a clearing becomes a solid tree cell.
func _make_forest(fields: Array) -> void:
	var clear: Array = []
	var roots: Array = []
	for b in [PLAYER_BASE]:
		var bc := G.cell_of(Vector3(b.x, 0, b.y))
		clear.append(Vector3i(bc.x, bc.y, 9))
	if not level.is_empty():   # #186: a mission's enemy base has the full skirmish layout; keep all of it clear of trees
		var ec := G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))
		clear.append(Vector3i(ec.x, ec.y, 13))
		for b in level.start.buildings:   # outposts away from the base (mission 9's bridge head), and scripted build-up spots
			if int(b[1]) == G.ENEMY:
				clear.append(Vector3i(int(b[2][0]), int(b[2][1]), 4))
		for pl in level.get("enemy_plan", []):
			clear.append(Vector3i(int(pl[1][0]), int(pl[1][1]), 4))
	for f in fields + [Vector2(96, 96)]:
		var fc := G.cell_of(Vector3(f.x, 0, f.y))
		clear.append(Vector3i(fc.x, fc.y, 6))
		roots.append(fc)
	var pb := G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y))
	var eb := G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))
	var res: Dictionary = Forest.generate(OS.get_environment("SHARDFALL_MAP_SEED").to_int() + 11, pb, eb, clear, roots)
	forest_info = res
	var open: PackedByteArray = res["open"]
	if OS.get_environment("SHARDFALL_TEST") == "aivai":  # lab only: is the road layout mirror-symmetric?
		print(Forest.symmetry_line(open, G.N, pb, eb))
	var leaf :=Models.mat(Color(0.12, 0.28, 0.13), 0.0, 0.85)
	var road_m := Models.mat(Color(0.36, 0.28, 0.18), 0.0, 1.0)
	var cells: Array = []
	var roads: Array = []
	for y in G.N:
		for x in G.N:
			if open[y * G.N + x] == 1:
				roads.append(Vector2i(x, y))
			else:
				cells.append(Vector2i(x, y))
				G.tree_cells[Vector2i(x, y)] = true
				G.set_solid(Vector2i(x, y), Vector2i.ONE, true)
	G.forest_cover = Forest.cover(open, G.N)
	# Change #47b: canopy over about two-thirds of the old road cells (feature "canopy").
	if G.Features.on("canopy"):
		G.canopy = Forest.canopy(open, G.N, pb, eb)
		_make_canopy_overlay(roads)
	if MapChoice.river(level.is_empty()):  # #143: the map choice (or the older env vars)
		_make_river()
		if MapChoice.bridge(level.is_empty()):
			_make_bridge()
		if MapChoice.ferry(level.is_empty()):
			_make_ferry()
	# Change #50: territorial Unknowns in the forest (feature "unknowns", off with SHARDFALL_UNKNOWNS=0).
	if G.Features.on("unknowns") and OS.get_environment("SHARDFALL_UNKNOWNS") != "0":
		var avoid: Array = [Vector3i(pb.x, pb.y, G.Unknowns.AVOID_BASE), Vector3i(eb.x, eb.y, G.Unknowns.AVOID_BASE)]
		var targets: Array = [pb, eb]
		for f in fields + [Vector2(96, 96)]:
			var fc2 := G.cell_of(Vector3(f.x, 0, f.y))
			avoid.append(Vector3i(fc2.x, fc2.y, G.Unknowns.AVOID_FIELD))
			avoid.append(Vector3i(G.N - 1 - fc2.x, G.N - 1 - fc2.y, G.Unknowns.AVOID_FIELD))
			targets.append(fc2)
			targets.append(Vector2i(G.N - 1 - fc2.x, G.N - 1 - fc2.y))
		var urng := RandomNumberGenerator.new()
		urng.seed = OS.get_environment("SHARDFALL_MAP_SEED").to_int() + 23
		var spots: Array = G.Unknowns.place(open, G.N, urng, avoid, G.water, targets)
		G.Unknowns.create(spots, G.canopy, G.N, self)
	# One MultiMesh each (thousands of cells): cheap cones for trees, flat quads for the dirt.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.5
	cone.height = 4.5
	cone.material = leaf
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.mesh = cone
	if Models.art_look() == "new":   # faceted desert trees, same size and centre as the cone
		tmm.mesh = ArtKit.tree_mesh(0)
		tmm.mesh.surface_set_material(0, ArtKit.vertex_material())
	tmm.instance_count = cells.size()
	for i in cells.size():
		var p := G.cell_center(cells[i])
		var sc := 0.8 + 0.5 * float((cells[i].x * 7 + cells[i].y * 13) % 5) / 4.0
		tmm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(p.x, 2.25 * sc, p.z)))
		G.tree_idx[cells[i]] = i
		if G.water.has(cells[i]) and Water.mode() != "off":   # #144: no trees standing in the river (drawing only; the cell is solid anyway)
			tmm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	G.tree_mm = tmm
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tmm
	add_child(tmi)
	var quad := BoxMesh.new()
	quad.size = Vector3(G.CELL, 0.03, G.CELL)
	quad.material = road_m
	var rmm := MultiMesh.new()
	rmm.transform_format = MultiMesh.TRANSFORM_3D
	rmm.mesh = quad
	rmm.instance_count = roads.size()
	for i in roads.size():
		rmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, G.cell_center(roads[i]) + Vector3(0, 0.02, 0)))
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = rmm
	add_child(rmi)


func _make_river() -> void:
	var cells: Array = []
	for y in G.N:
		for x in G.N:
			var t := float(x + y) - float(G.N)
			var d: float = RIVER_BEND * exp(-pow(t / 22.0, 2.0))
			if absf(float(x - y) - d) <= RIVER_HALF:
				var c := Vector2i(x, y)
				cells.append(c)
				G.water[c] = true
				G.set_solid(c, Vector2i.ONE, true)
	water_info = Water.river(self, cells, G.N, RIVER_BEND)   # #144: drawing only (flow, waterfall); mode "off" = the old flat quads


## Job change #144: small decorative lakes in solid forest beside the river (drawing only: the cells stay forest).
func _make_ponds(all_fields: Array) -> void:
	var bases: Array = [G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y)), G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))]
	var fcs: Array = []
	for f in all_fields + [Vector2(96, 96)]:
		fcs.append(G.cell_of(Vector3(f.x, 0, f.y)))
	var hill_cells := {}
	for p in G.hills:
		for c in p["top"] + p["ramp"] + p["ring"]:
			hill_cells[c] = true
	var forest_cell := func(c: Vector2i) -> bool:
		return G.tree_cells.has(c) and not G.water.has(c) and not hill_cells.has(c)
	if Water.mode() == "off":
		return
	water_info["mountain"] = RiverScenery.mountain(self, G.N)   # #150: corner mountain, the river springs from it
	water_info["ponds"] = RiverScenery.build(self, G.N, bases, fcs, forest_cell)   # lake on the river + small pond with a stream


func _make_bridge() -> void:
	var cells: Array = []
	for c in G.water.keys():
		if c.x + c.y >= G.N and c.x + c.y <= G.N + 2:
			cells.append(c)
	if cells.is_empty():
		return
	var b = BridgeScript.new()
	b.init(cells, G.PLAYER)
	add_child(b)


func _make_ferry() -> void:
	if G.water.is_empty():
		return
	var mid := Vector2(G.N * 0.5, G.N * 0.5)
	var w := Vector2i(-1, -1)
	var best := 1e9
	for c in G.water.keys():
		var dd := Vector2(c).distance_squared_to(mid)
		if dd < best:
			best = dd
			w = c
	var best_width := 1 << 20
	var pair: Array = []
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
		var a := _steps_to_land(w, d)
		var b := _steps_to_land(w, -d)
		if a > 0 and b > 0 and a + b < best_width:
			best_width = a + b
			pair = [w + d * a, w - d * b]
	if pair.is_empty():
		return
	var f = FerryScript.new()
	f.init(G.cell_center(pair[0]), G.cell_center(pair[1]))
	add_child(f)


## Steps from water cell c along d until the first dry, open cell (-1 if none within 15).
func _steps_to_land(c: Vector2i, d: Vector2i) -> int:
	for k in range(1, 16):
		var q := c + d * k
		if q.x < 0 or q.y < 0 or q.x >= G.N or q.y >= G.N:
			return -1
		if G.is_open(q) and not G.water.has(q):
			return k
	return -1


func _cluster_shape(n: int) -> Array:
	var cells: Array = [Vector2i.ZERO]
	while cells.size() < n:
		var c: Vector2i = cells[rng.randi() % cells.size()]
		var d: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rng.randi() % 4]
		if not cells.has(c + d):
			cells.append(c + d)
	return cells


func _cluster(origin: Vector2i, shape: Array, is_rock: bool, mirrored: bool) -> void:
	var rock_m := Models.mat(Color(0.42, 0.4, 0.37), 0.05, 0.95)
	var rock_m2 := Models.mat(Color(0.33, 0.32, 0.3), 0.05, 0.95)
	var trunk_m := Models.mat(Color(0.32, 0.22, 0.14), 0.0, 0.9)
	var leaf_m := Models.mat(Color(0.15, 0.3, 0.14), 0.0, 0.85)
	var leaf_m2 := Models.mat(Color(0.2, 0.36, 0.16), 0.0, 0.85)
	for off in shape:
		var c: Vector2i = origin + (-off if mirrored else off)
		if not G.is_open(c) or c.x < 1 or c.y < 1 or c.x >= G.N - 1 or c.y >= G.N - 1:
			continue
		G.set_solid(c, Vector2i.ONE, true)
		obstacle_cells.append(c)
		scenery_kind[c] = "rock" if is_rock else "tree"
		var base := G.cell_center(c)
		var holder := Node3D.new()
		holder.position = base
		add_child(holder)
		scenery_nodes[c] = holder
		if is_rock:
			for i in rng.randi_range(1, 2):
				var rp := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				var ri: int = rng.randi() % ROCKS.size()
				var rn: String = ROCKS[ri]
				if Models.rock_model(holder, "nature/%s.glb" % rn, rng.randf_range(2.0, 2.9), rp, rng.randf() * TAU, ri) == null:
					var r := Models.ball(holder, 1.0, rp + Vector3(0, 0.3, 0), rock_m if rng.randf() < 0.6 else rock_m2, 6)
					r.scale = Vector3(rng.randf_range(0.9, 1.5), rng.randf_range(0.6, 1.6), rng.randf_range(0.9, 1.5))
		else:
			for i in rng.randi_range(1, 2):
				var tp := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
				var tn: String = TREES[rng.randi() % TREES.size()]
				if Models.model(holder, "nature/%s.glb" % tn, rng.randf_range(3.2, 5.0), tp, rng.randf() * TAU, null, true) != null:
					continue
				var hgt := rng.randf_range(0.8, 1.3)
				var tree := Node3D.new()
				tree.position = tp
				tree.scale = Vector3.ONE * hgt
				holder.add_child(tree)
				Models.cyl(tree, 0.18, 1.4, Vector3(0, 0.7, 0), trunk_m)
				Models.cyl(tree, 1.2, 2.6, Vector3(0, 2.4, 0), leaf_m if rng.randf() < 0.5 else leaf_m2, Vector3.ZERO, 0.0)
				Models.cyl(tree, 0.85, 1.9, Vector3(0, 3.5, 0), leaf_m, Vector3.ZERO, 0.0)


func _field(center: Vector2, n: int, mirror_of: Array = []) -> Array:
	var patch := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 10.0
	cm.bottom_radius = 10.0
	cm.height = 0.02
	patch.mesh = cm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.15, 0.32, 0.3, 0.45)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Job #141: lit + shadowed, this thin see-through disc produced stray NaN/over-bright pixels that the glow
	# spread into random full-width white flashes (even while paused). Unlit and shadow-free is stable.
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.material_override = pmat
	patch.position = Vector3(center.x, 0.015, center.y)
	add_child(patch)
	var layout: Array = []   # [cell, jitter] per crystal, so the mirrored field can copy it
	if not mirror_of.is_empty():
		for item in mirror_of:
			var mc := Vector2i(G.N - 1 - item[0].x, G.N - 1 - item[0].y)
			var mcr = CrystalScript.new()
			mcr.position = G.cell_center(mc) - Vector3(item[1].x, 0.0, item[1].y)
			mcr.setup(rng)
			add_child(mcr)
			G.crystals.append(mcr)
			G.crystal_cells[mc] = true
		return mirror_of
	var made := 0
	var tries := 0
	while made < n and tries < 200:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 8.0
		var p := Vector3(center.x + cos(a) * r, 0.0, center.y + sin(a) * r)
		var c := G.cell_of(p)
		if not G.is_open(c) or G.crystal_cells.has(c):
			continue
		var cr = CrystalScript.new()
		var jit := Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
		cr.position = G.cell_center(c) + Vector3(jit.x, 0.0, jit.y)
		cr.setup(rng)
		add_child(cr)
		G.crystals.append(cr)
		G.crystal_cells[c] = true
		layout.append([c, jit])
		made += 1
	return layout


## Tim 2026-12-24: every side that starts with foot soldiers starts with one medic beside them.
func _add_start_medics() -> void:
	if not G.Features.kind_on("medic"):
		return
	for team in 2:
		var men: Array = G.units_of(team, "trooper")
		if not men.is_empty() and G.units_of(team, "medic").is_empty():
			spawn_unit("medic", team, G.cell_center(G.nearest_open(G.cell_of(men[0].position + Vector3(-2.0, 0.0, 2.0)))))


func _make_bases() -> void:
	if not level.is_empty():
		_make_level_bases()
		if int(level.get("id", 0)) < 101 and OS.get_environment("SHARDFALL_TEST") == "":   # drills and tests count units exactly
			_add_start_medics()
		return
	var p := G.PLAYER
	var e := G.ENEMY
	if OS.get_environment("SHARDFALL_TEST") == "aivai":
		_spawn_mirrored_start(p)   # lab only: both sides get the same start (reports/aivai-findings.md)
	else:
		spawn_building("hq", p, Vector2i(14, 74), true)
		spawn_building("power", p, Vector2i(20, 75), true)
		var pref = spawn_building("refinery", p, Vector2i(13, 68), true)
		spawn_unit("harvester", p, pref.dock_point())
		for i in 2:
			spawn_unit("tank", p, Vector3(50.0 + i * 4.0, 0.0, 146.0))
		for i in 4:
			spawn_unit("trooper", p, Vector3(46.0 + i * 2.0, 0.0, 139.0))
		spawn_unit("buggy", p, Vector3(56.0, 0.0, 139.0))

	spawn_building("hq", e, Vector2i(78, 18), true)
	spawn_building("power", e, Vector2i(73, 18), true)
	spawn_building("power", e, Vector2i(88, 18), true)
	var eref = spawn_building("refinery", e, Vector2i(79, 25), true)
	spawn_building("barracks", e, Vector2i(72, 22), true)
	spawn_building("factory", e, Vector2i(84, 22), true)
	spawn_building("turret", e, Vector2i(74, 30), true)
	spawn_building("turret", e, Vector2i(84, 30), true)
	spawn_building("popup", e, Vector2i(79, 31), true)
	spawn_unit("harvester", e, eref.dock_point())
	spawn_unit("tank", e, Vector3(156.0, 0.0, 66.0))
	for i in 3:
		spawn_unit("trooper", e, Vector3(150.0 + i * 2.0, 0.0, 64.0))
	if OS.get_environment("SHARDFALL_TEST") == "":
		_add_start_medics()
	_garrison_hill()


func _spawn_mirrored_start(team: int) -> void:
	var pref = null
	for entry in ENEMY_START_BUILDINGS:
		var kind: String = entry[0]
		var s: Vector2i = G.BUILDINGS[kind]["size"]
		# Exact mirror of the enemy footprint (cell i -> N-1-i). The old constant 92 was 3 cells off.
		var c := Vector2i(G.N - 1 - entry[1] - (s.x - 1), G.N - 1 - entry[2] - (s.y - 1))
		var b = spawn_building(kind, team, c, true)
		if kind == "refinery":
			pref = b
	spawn_unit("harvester", team, pref.dock_point())
	# World mirror of a point is MAP - x (MAP = 192 m). The old 194 put units 2 m too far out.
	spawn_unit("tank", team, Vector3(G.MAP - 156.0, 0.0, G.MAP - 66.0))
	for i in 3:
		spawn_unit("trooper", team, Vector3(G.MAP - 150.0 - i * 2.0, 0.0, G.MAP - 64.0))


## Change #57 step 3b (only with plateaus, SHARDFALL_HILLS=1): two enemy troopers start on the plateau top
## nearest the enemy base, so the AI holds one hill from the first second.
func _garrison_hill() -> void:
	# Opt-in (SHARDFALL_GARRISON=1): in a 510 s run the garrison coincided with 42 harvester stalls (0 without),
	# probably because squad orders pull the troopers off the hill into the enemy harvest corridor. Not default yet.
	if G.hills.is_empty() or OS.get_environment("SHARDFALL_GARRISON") != "1":
		return
	var ec := G.cell_of(Vector3(ENEMY_BASE.x, 0, ENEMY_BASE.y))
	var best: Dictionary = G.hills[0]
	for p in G.hills:
		if Vector2(p["hill"]).distance_to(Vector2(ec)) < Vector2(best["hill"]).distance_to(Vector2(ec)):
			best = p
	for i in 2:
		var gu = spawn_unit("trooper", G.ENEMY, G.cell_center(best["hill"]))
		# Leave the squad before any squad order can move it (squads are enemy-AI command too).
		gu.garrison = true
		for sq in G.squads[G.ENEMY]:
			sq.remove(gu)
		_garrison.append(gu)


func spawn_unit(kind: String, team: int, at: Vector3, rally = null):
	var u = UnitScript.new()
	var c: Vector2i = G.nearest_open(G.cell_of(at))
	u.position = G.cell_center(c) + Vector3(G.grng.randf_range(-0.4, 0.4), 0.0, G.grng.randf_range(-0.4, 0.4))
	u.init(kind, team)
	add_child(u)
	G.units.append(u)
	if G.time > 0.5:   # start units do not count as "built"
		G.stats["units_built"][team] += 1
	if team == G.ENEMY:
		u.visible = false
	if kind == "harvester":
		u.start_harvest(null)
	elif rally != null and not (team == G.PLAYER and ((kind in ["scout", "airscout"] and G.Features.on("auto_scouts")) or (kind == "spy" and G.Features.on("auto_spies")))):
		G.issue(team, {"type": "move", "units": [u], "sim": true, "auto": true, "pos": rally + Vector3(G.grng.randf_range(-2.5, 2.5), 0.0, G.grng.randf_range(-2.5, 2.5))})
	# Join after the rally order: a direct order would take the unit out of its squad (Job change #35).
	G.join_squad(u)
	return u


func spawn_building(kind: String, team: int, c0: Vector2i, instant: bool):
	var b = BuildingScript.new()
	b.init(kind, team, c0, instant)
	if kind == "bunker":
		G.claim_bunker(team)
	if not instant:
		G.feat_use(kind)
	add_child(b)
	G.buildings.append(b)
	if G.time > 0.5:
		G.stats["bldgs_built"][team] += 1
	if team == G.ENEMY:
		b.visible = b.seen
	for u in G.units:
		if not G.is_open(G.cell_of(u.position)):
			u.position = G.cell_center(G.nearest_open(G.cell_of(u.position)))
	return b


# ---------------------------------------------------------------- per-frame

## Spawns the start buildings and units of the campaign level in `level` (data in scripts/levels.gd).
func _make_level_bases() -> void:
	for b in level.start.buildings:
		spawn_building(b[0], b[1], Vector2i(b[2][0], b[2][1]), true)
	for u in level.start.units:
		var su = spawn_unit(u[0], u[1], Vector3(u[2][0], 0.0, u[2][1]))
		if u.size() > 3 and str(u[3]) != "":
			preload("res://scripts/drills.gd").tag_unit(str(u[3]), su)   # #182: "convoy" / "company" groups


## Change #47b: darker green strip over canopy road cells (drawn above the dirt, below the units).
func _make_canopy_overlay(roads: Array) -> void:
	var cells: Array = []
	for c in roads:
		if G.canopy[c.y * G.N + c.x] == 1:
			cells.append(c)
	if cells.is_empty():
		return
	var quad := BoxMesh.new()
	quad.size = Vector3(G.CELL, 0.01, G.CELL)
	quad.material = Models.mat(Color(0.08, 0.2, 0.09), 0.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, G.cell_center(cells[i]) + Vector3(0, 0.045, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)


## First cell in list whose centre is between lo and hi metres from p (Vector2i, or Vector2i(-1,-1)).
func _cell_at_distance(list: Array, p: Vector3, lo: float, hi: float) -> Vector2i:
	for c in list:
		var d := G.cell_center(c).distance_to(p)
		if d >= lo and d <= hi:
			return c
	return Vector2i(-1, -1)


## Change #55 step 3: the enemy AI places one bunker in the current phase, and not a second one in the same phase.
## Its own think tick is stopped here so only the direct calls below act.
func _bunker_ai_stage(ok: Dictionary) -> void:
	ai.think = 99.0
	var E := G.ENEMY
	spawn_building("barracks", E, _quiet_cell(Vector2i(3, 3)), true)
	G.money[E] = 2000
	var before := _team_bunkers(E)
	ai._bunker()
	var after_one := _team_bunkers(E)
	ok["ai_places_bunker"] = after_one == before + 1 and not G.bunker_free(E)
	ai._bunker()
	ok["ai_one_per_phase"] = _team_bunkers(E) == after_one


func _team_bunkers(team: int) -> int:
	var n := 0
	for b in G.buildings:
		if b.team == team and b.kind == "bunker":
			n += 1
	return n


func _quiet_cell(size: Vector2i) -> Vector2i:
	var base: Vector2i = G.cell_of(Vector3(110.0, 0.0, 150.0))
	for dz in range(0, 60, 4):
		for dx in range(0, 60, 4):
			if G.area_free(base + Vector2i(dx, dz), size):
				return base + Vector2i(dx, dz)
	return base


## Change #56: a player spy that reaches the enemy Command Center records every enemy building as a ghost,
## then it is spent (removed without counting as a loss). Killed on the way = nothing recorded.
func _update_spies() -> void:
	for u in G.units:
		if is_instance_valid(u) and u.kind == "spy" and u.alive and u.team == G.PLAYER and G.Spies.arrived(u, G.ENEMY):
			_spy_report(u)


func _spy_report(spy) -> void:
	for s in G.Spies.snapshot(G.ENEMY):
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(float(s["size"].x) * G.CELL, 3.0, float(s["size"].y) * G.CELL)
		m.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.7, 0.5, 1.0, 0.35)
		m.material_override = mat
		m.position = s["pos"] + Vector3(0.0, 1.5, 0.0)
		add_child(m)
		spy_ghosts.append(m)
	spy.die()
	G.lost[G.PLAYER] -= 1  # a spy spent on purpose is not a loss


## Stage 2 of SHARDFALL_TEST=spy: the AI's own spy. Rolls the AI's queue (5% a tick, so 400 rolls queue one),
## checks it cannot queue a second, then sends a spy with 9999 HP to the player's Command Center.
func _spy_ai_stage() -> void:
	var st: Dictionary = _scn["ai"]
	var ok: Dictionary = st["ok"]
	if st["stage"] == 0:
		G.spy_used[G.ENEMY] = false
		G.money[G.ENEMY] = 5000
		for i in 400:
			ai._spy()
			if G.spy_used[G.ENEMY]:
				break
		ok["ai_queues_spy"] = G.spy_used[G.ENEMY] and G.queues[G.ENEMY]["barracks"].count("spy") == 1
		for i in 50:
			ai._spy()
		ok["ai_one_only"] = G.queues[G.ENEMY]["barracks"].count("spy") == 1
		G.queues[G.ENEMY]["barracks"].clear()
		G.spy_used[G.ENEMY] = false
		var ehq: Vector3 = G.nearest_building(G.ENEMY, "hq", Vector3.ZERO).position
		var s = spawn_unit("spy", G.ENEMY, ehq + Vector3(12.0, 0.0, 0.0))
		s.hp = 9999.0  # the player's turrets would kill a 30 HP spy on the way; this checks the arrival path
		st["sp"] = s
		st["lost0"] = G.lost[G.ENEMY]
		st["t0"] = G.time
		st["stage"] = 1
		return
	ai._spy()
	var s = st["sp"]
	var gone: bool = not is_instance_valid(s) or not s.alive
	if not gone and G.time - st["t0"] < 150.0:
		return
	ok["ai_spy_sent_and_spent"] = gone
	ok["ai_spy_not_a_loss"] = G.lost[G.ENEMY] == st["lost0"]
	var all_ok := true
	for k in _scn["ok"]:
		all_ok = all_ok and bool(_scn["ok"][k])
	for k in ok:
		all_ok = all_ok and bool(ok[k])
	print("SPY %s %s %s" % ["PASS" if all_ok else "FAIL", _scn["ok"], ok])
	get_tree().quit()


func _hills_static() -> Dictionary:
	var plans: Array = G.hills
	var n_single := 0
	var n_levels := 0
	for p in plans:
		if Hills.single_ramp(p):
			n_single += 1
		var top_ok: bool = G.level_at(G.cell_center(p["hill"])) == Hills.TOP_LEVEL
		var ramp_ok: bool = G.level_at(G.cell_center(p["ramp"][0])) == Hills.RAMP_LEVEL
		if top_ok and ramp_ok:
			n_levels += 1
	var fields: Array = []
	for f in [Vector2(96, 96), Vector2(65, 147), Vector2(41, 101), Vector2(113, 167)]:
		fields.append(G.cell_of(Vector3(f.x, 0, f.y)))
		fields.append(G.cell_of(Vector3(G.MAP - f.x, 0, G.MAP - f.y)))
	var bases: Array = [G.cell_of(Vector3(PLAYER_BASE.x, 0, PLAYER_BASE.y))]
	# Fields only: the enemy base cell is solid (its building is placed after the map), so the base check is
	# done when the plateau is placed (Hills.make). Every field must still be reachable from the player base.
	var conn: bool = Hills.connected([bases[0]], fields)
	var ok: bool = plans.size() == 6 and n_single == plans.size() and n_levels == plans.size() and conn
	return {"ok": ok, "n": plans.size(), "single": n_single, "levels": n_levels, "conn": conn}


## An open (walkable) cell centre well inside a territory; k picks which one (units on tree cells get pushed out).
func _road_in(t: Dictionary, k: int) -> Vector3:
	var cells: Array = []
	var r: int = t["r"] - 2
	while cells.is_empty() and r <= t["r"]:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c: Vector2i = t["c"] + Vector2i(dx, dy)
				if dx * dx + dy * dy <= r * r and G.is_open(c):
					cells.append(c)
		r += 1
	return G.cell_center(cells[mini(k * 5, cells.size() - 1)])
