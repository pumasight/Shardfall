extends RefCounted
## 3D models: Kenney CC0 art from assets/ (see assets/CREDITS.txt), with simple-shape
## fallbacks if a model file is missing.

const DARK := Color(0.16, 0.17, 0.18)
const STEEL := Color(0.45, 0.47, 0.5)
const CONCRETE := Color(0.6, 0.58, 0.54)
const SHARD := Color(0.3, 1.0, 0.85)

static var _mats := {}
static var _meshes := {}
static var _res := {}
static var _warned := {}
static var _tints := {}


static func mat(c: Color, metal: float = 0.2, rough: float = 0.7, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [c.to_html(), metal, rough, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m


static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var key := "box%s" % size
	if not _meshes.has(key):
		var b := BoxMesh.new()
		b.size = size
		_meshes[key] = b
	return _add(parent, _meshes[key], pos, m, rot)


static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, r_top: float = -1.0) -> MeshInstance3D:
	var top := r if r_top < 0.0 else r_top
	var key := "cyl%s|%s|%s" % [r, top, h]
	if not _meshes.has(key):
		var c := CylinderMesh.new()
		c.bottom_radius = r
		c.top_radius = top
		c.height = h
		c.radial_segments = 16
		_meshes[key] = c
	return _add(parent, _meshes[key], pos, m, rot)


static func ball(parent: Node3D, r: float, pos: Vector3, m: Material, segs: int = 16) -> MeshInstance3D:
	var key := "ball%s|%s" % [r, segs]
	if not _meshes.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = segs
		s.rings = maxi(3, segs / 2)
		_meshes[key] = s
	return _add(parent, _meshes[key], pos, m, Vector3.ZERO)


static func capsule(parent: Node3D, r: float, h: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var key := "cap%s|%s" % [r, h]
	if not _meshes.has(key):
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = h
		_meshes[key] = c
	return _add(parent, _meshes[key], pos, m, Vector3.ZERO)


static func prism(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var key := "prism%s" % size
	if not _meshes.has(key):
		var p := PrismMesh.new()
		p.size = size
		_meshes[key] = p
	return _add(parent, _meshes[key], pos, m, Vector3.ZERO)


static func marker(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## Units face +Z. Returns the parts the unit script animates.
static func _prim_unit(root: Node3D, kind: String, tc: Color) -> Dictionary:
	var team_m := mat(tc, 0.35, 0.5, 0.25)
	var dark_m := mat(DARK, 0.4, 0.6)
	var steel_m := mat(STEEL, 0.6, 0.4)
	var body := Node3D.new()
	root.add_child(body)
	var out := {"body": body}
	match kind:
		"trooper", "rocket":
			capsule(body, 0.24, 1.2, Vector3(0, 0.75, 0), team_m)
			ball(body, 0.2, Vector3(0, 1.5, 0), dark_m, 10)
			box(body, Vector3(0.09, 0.09, 0.7), Vector3(0.2, 1.05, 0.3), dark_m)
			if kind == "rocket":
				cyl(body, 0.11, 1.0, Vector3(0.22, 1.45, 0.05), mat(Color(0.35, 0.4, 0.25)), Vector3(PI / 2, 0, 0))
				out["muzzle"] = marker(body, Vector3(0.22, 1.45, 0.6))
			else:
				out["muzzle"] = marker(body, Vector3(0.2, 1.05, 0.7))
			body.scale = Vector3.ONE * 1.25
		"scout", "spy":
			capsule(body, 0.18, 0.9, Vector3(0, 0.55, 0), team_m)
			ball(body, 0.16, Vector3(0, 1.1, 0), dark_m, 10)
			body.scale = Vector3.ONE * 1.1
		"airscout":
			box(body, Vector3(0.5, 0.15, 0.9), Vector3(0, 0.5, 0), team_m)
			box(body, Vector3(1.8, 0.05, 0.25), Vector3(0, 0.6, 0), dark_m)
			ball(body, 0.18, Vector3(0, 0.62, 0.3), dark_m, 8)
		"medic":
			capsule(body, 0.2, 1.0, Vector3(0, 0.6, 0), mat(Color(0.85, 0.87, 0.82)))
			ball(body, 0.17, Vector3(0, 1.2, 0), dark_m, 10)
			box(body, Vector3(0.34, 0.1, 0.05), Vector3(0, 0.8, 0.2), mat(Color(0.8, 0.15, 0.15)))
			box(body, Vector3(0.1, 0.34, 0.05), Vector3(0, 0.8, 0.2), mat(Color(0.8, 0.15, 0.15)))
			body.scale = Vector3.ONE * 1.15
		"sensor":
			box(body, Vector3(0.7, 0.2, 0.7), Vector3(0, 0.4, 0), team_m)
			ball(body, 0.3, Vector3(0, 0.8, 0), dark_m, 10)
		"buggy":
			box(body, Vector3(1.5, 0.45, 2.5), Vector3(0, 0.7, 0), team_m)
			box(body, Vector3(1.3, 0.5, 1.0), Vector3(0, 1.15, -0.3), dark_m)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					cyl(body, 0.4, 0.32, Vector3(0.85 * sx, 0.4, 0.85 * sz), dark_m, Vector3(0, 0, PI / 2))
			var gun := marker(body, Vector3(0, 1.45, 0.2))
			box(gun, Vector3(0.35, 0.3, 0.4), Vector3.ZERO, steel_m)
			box(gun, Vector3(0.1, 0.1, 0.9), Vector3(0, 0, 0.55), dark_m)
			out["turret"] = gun
			out["muzzle"] = marker(gun, Vector3(0, 0, 1.0))
		"hunter":
			# Change #19: a low, narrow wedge with a swept nose and a small rocket pod: reads as "fast raider".
			box(body, Vector3(1.0, 0.35, 2.4), Vector3(0, 0.55, 0), team_m)
			box(body, Vector3(0.6, 0.3, 1.0), Vector3(0, 0.85, -0.3), dark_m)
			box(body, Vector3(0.3, 0.2, 0.9), Vector3(0, 0.45, 1.4), team_m)
			for sx in [-1.0, 1.0]:
				cyl(body, 0.35, 0.28, Vector3(0.6 * sx, 0.35, 0.8), dark_m, Vector3(0, 0, PI / 2))
				cyl(body, 0.35, 0.28, Vector3(0.6 * sx, 0.35, -0.8), dark_m, Vector3(0, 0, PI / 2))
			var pod := marker(body, Vector3(0, 1.1, 0.1))
			box(pod, Vector3(0.45, 0.25, 0.5), Vector3.ZERO, steel_m)
			out["turret"] = pod
			out["muzzle"] = marker(pod, Vector3(0, 0, 0.6))
		"tank":
			box(body, Vector3(2.0, 0.7, 3.0), Vector3(0, 0.75, 0), team_m)
			box(body, Vector3(0.55, 0.8, 3.3), Vector3(1.15, 0.45, 0), dark_m)
			box(body, Vector3(0.55, 0.8, 3.3), Vector3(-1.15, 0.45, 0), dark_m)
			var tur := marker(body, Vector3(0, 1.1, -0.2))
			box(tur, Vector3(1.4, 0.6, 1.6), Vector3(0, 0.3, 0), mat(tc.darkened(0.25), 0.35, 0.5))
			cyl(tur, 0.11, 2.2, Vector3(0, 0.35, 1.8), steel_m, Vector3(PI / 2, 0, 0))
			out["turret"] = tur
			out["muzzle"] = marker(tur, Vector3(0, 0.35, 2.9))
		"mortar":
			box(body, Vector3(0.6, 0.7, 3.0), Vector3(1.1, 0.4, 0), dark_m)
			box(body, Vector3(0.6, 0.7, 3.0), Vector3(-1.1, 0.4, 0), dark_m)
			box(body, Vector3(1.9, 0.5, 2.6), Vector3(0, 0.85, 0), team_m)
			var mt := marker(body, Vector3(0, 1.2, -0.2))
			cyl(mt, 0.28, 2.0, Vector3(0, 0.7, 0.7), steel_m, Vector3(-1.0, 0, 0))
			out["turret"] = mt
			out["muzzle"] = marker(mt, Vector3(0, 1.45, 1.45))
		"harvester":
			var hm := mat(Color(0.8, 0.62, 0.18), 0.3, 0.6)
			box(body, Vector3(0.6, 0.9, 3.8), Vector3(1.2, 0.45, 0), dark_m)
			box(body, Vector3(0.6, 0.9, 3.8), Vector3(-1.2, 0.45, 0), dark_m)
			box(body, Vector3(2.2, 1.1, 3.6), Vector3(0, 1.15, 0), hm)
			box(body, Vector3(2.25, 0.25, 3.65), Vector3(0, 1.35, 0), team_m)
			box(body, Vector3(1.1, 0.9, 1.0), Vector3(0.5, 2.1, 1.2), team_m)
			box(body, Vector3(0.9, 0.3, 0.05), Vector3(0.5, 2.2, 1.71), mat(Color(0.5, 0.8, 1.0), 0.1, 0.1, 1.5))
			box(body, Vector3(2.4, 0.5, 0.8), Vector3(0, 0.5, 2.1), steel_m, Vector3(0.4, 0, 0))
			var cargo := marker(body, Vector3(-0.2, 1.7, -0.7))
			box(cargo, Vector3(1.4, 0.8, 1.6), Vector3(0, 0.4, 0), mat(SHARD, 0.1, 0.2, 2.5))
			out["cargo"] = cargo
	return out


## Buildings are centered on their footprint, front (exit side) facing +Z.
static func _prim_building(root: Node3D, kind: String, tc: Color) -> Dictionary:
	var team_m := mat(tc, 0.3, 0.55, 0.25)
	var conc := mat(CONCRETE, 0.05, 0.9)
	var dark_m := mat(DARK, 0.3, 0.7)
	var steel_m := mat(STEEL, 0.6, 0.4)
	var lights := mat(Color(1.0, 0.92, 0.7), 0.0, 0.5, 2.0)
	var out := {}
	match kind:
		"hq":
			box(root, Vector3(7.6, 1.6, 7.6), Vector3(0, 0.8, 0), conc)
			box(root, Vector3(5.6, 3.0, 5.6), Vector3(0, 3.1, 0), team_m)
			box(root, Vector3(5.7, 0.35, 5.7), Vector3(0, 2.3, 0), lights)
			box(root, Vector3(2.4, 1.2, 0.3), Vector3(0, 1.0, 3.85), dark_m)
			cyl(root, 0.5, 3.0, Vector3(2.0, 6.0, 2.0), steel_m)
			var dish := marker(root, Vector3(2.0, 7.6, 2.0))
			cyl(dish, 1.6, 0.25, Vector3(0, 0, 0.2), steel_m, Vector3(-0.9, 0, 0))
			out["spin"] = dish
		"power":
			box(root, Vector3(5.6, 1.2, 5.6), Vector3(0, 0.6, 0), conc)
			for sx in [-1.0, 1.0]:
				cyl(root, 1.1, 4.4, Vector3(1.3 * sx, 3.4, -0.6), conc, Vector3.ZERO, 0.8)
				cyl(root, 0.85, 0.3, Vector3(1.3 * sx, 5.7, -0.6), mat(Color(0.4, 0.9, 1.0), 0.0, 0.3, 3.0))
			box(root, Vector3(2.5, 1.6, 1.8), Vector3(0, 2.0, 1.6), team_m)
		"refinery":
			box(root, Vector3(5.0, 3.0, 4.2), Vector3(-1.2, 1.5, -0.6), team_m)
			box(root, Vector3(5.2, 0.4, 4.4), Vector3(-1.2, 3.1, -0.6), conc)
			cyl(root, 1.3, 5.0, Vector3(2.4, 2.5, -1.0), steel_m)
			ball(root, 1.3, Vector3(2.4, 5.0, -1.0), steel_m)
			box(root, Vector3(3.4, 0.2, 2.2), Vector3(1.6, 0.1, 2.0), mat(Color(0.85, 0.7, 0.15), 0.1, 0.8))
			box(root, Vector3(0.2, 1.0, 2.5), Vector3(-3.75, 1.8, -0.6), mat(SHARD, 0.1, 0.2, 2.0))
		"barracks":
			box(root, Vector3(5.4, 2.2, 4.6), Vector3(0, 1.1, 0), conc)
			prism(root, Vector3(5.6, 1.4, 4.8), Vector3(0, 2.9, 0), team_m)
			box(root, Vector3(1.6, 1.6, 0.2), Vector3(0, 0.8, 2.35), dark_m)
			cyl(root, 0.06, 4.0, Vector3(2.4, 2.0, 2.0), steel_m)
			box(root, Vector3(0.05, 0.6, 1.0), Vector3(2.4, 3.7, 1.5), mat(tc, 0.0, 0.6, 0.6))
		"factory":
			box(root, Vector3(7.4, 4.2, 6.4), Vector3(0, 2.1, -0.6), team_m)
			box(root, Vector3(7.6, 0.5, 6.6), Vector3(0, 4.45, -0.6), conc)
			box(root, Vector3(4.4, 3.2, 0.3), Vector3(0, 1.6, 2.65), dark_m)
			box(root, Vector3(4.8, 0.3, 0.32), Vector3(0, 3.35, 2.66), mat(Color(0.95, 0.75, 0.1), 0.1, 0.6))
			cyl(root, 0.5, 2.0, Vector3(-2.6, 5.5, -2.2), steel_m)
		"popup":
			cyl(root, 1.4, 0.8, Vector3(0, 0.4, 0), conc, Vector3.ZERO, 1.2)
			var phead := marker(root, Vector3(0, 0.8, 0))
			box(phead, Vector3(1.1, 0.7, 1.3), Vector3(0, 0.35, 0), team_m)
			cyl(phead, 0.12, 2.0, Vector3(0, 0.45, 1.4), steel_m, Vector3(PI / 2, 0, 0))
			out["head"] = phead
			out["muzzle"] = marker(phead, Vector3(0, 0.45, 2.4))
		"turret":
			cyl(root, 1.7, 1.0, Vector3(0, 0.5, 0), conc, Vector3.ZERO, 1.4)
			var head := marker(root, Vector3(0, 1.0, 0))
			box(head, Vector3(1.5, 0.9, 1.7), Vector3(0, 0.45, 0), team_m)
			cyl(head, 0.14, 2.6, Vector3(0, 0.55, 1.9), steel_m, Vector3(PI / 2, 0, 0))
			out["head"] = head
			out["muzzle"] = marker(head, Vector3(0, 0.55, 3.2))
	return out


# ---------------------------------------------------------------- real art

static func _aabb(n: Node, xf: Transform3D) -> AABB:
	var t := xf
	if n is Node3D:
		t = xf * n.transform
	var out := AABB()
	var have := false
	if n is MeshInstance3D and n.mesh != null:
		out = t * n.mesh.get_aabb()
		have = true
	for c in n.get_children():
		var b := _aabb(c, t)
		if b.size != Vector3.ZERO:
			out = b if not have else out.merge(b)
			have = true
	return out


## #104: the Kenney rock models ship with a salmon/teal "ore" material (they looked pink in play).
## Paint every mesh in a placed rock with one neutral rock colour so they read as rock, not as a resource.
## Job change #122 step 3b: Canopus desert rocks for the art look "new" (picked by the same index as the classic rock).
const CANOPUS_ROCKS := ["env_Desert_Rock_Large_A", "env_Desert_Rock_Large_B", "env_Desert_Rock_Large_C",
	"env_Desert_Rock_Large_D", "env_Desert_Rock_Small_A", "env_Desert_Rock_Small_B"]


static func rock_model(parent: Node3D, path: String, fit: float, pos: Vector3, rot_y: float = 0.0, idx: int = -1) -> Node3D:
	if idx >= 0 and art_look() == "new":
		var cn := model(parent, "canopus/models/%s.FBX" % CANOPUS_ROCKS[idx % CANOPUS_ROCKS.size()], fit * 1.1, pos, rot_y)
		if cn != null:
			return cn
	var n := model(parent, path, fit, pos, rot_y)
	if n != null:
		paint_all(n, mat(Color(0.42, 0.4, 0.37), 0.05, 0.95))
	return n

## #155 step 3: one shared material for Canopus rocks, cliffs and hills (the pack's cliff atlas, flat roughness).
static var _env_material: StandardMaterial3D

static func _env_mat() -> StandardMaterial3D:
	if _env_material == null:
		_env_material = StandardMaterial3D.new()
		var tex = load("res://assets/canopus/textures/txtr_canopus-iii_desert_cliffs_a_diff.png")
		if tex is Texture2D:
			_env_material.albedo_texture = tex
		_env_material.roughness = 0.95
	return _env_material


static func paint_all(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = m
	for c in n.get_children():
		paint_all(c, m)

static func _inst(r) -> Node3D:
	if r is PackedScene:
		return r.instantiate()
	var mi := MeshInstance3D.new()
	mi.mesh = r
	return mi


## Job change #122 step 2: the art look. "classic" = the built-in shapes and Kenney models (default);
## "new" = the Canopus III CC-BY models (trooper and tank so far). The player sets it with the F4 switch
## "Art look" (saved in features.json); SHARDFALL_ART=new overrides it, for tests and screenshots only.
## Visual only: the sim, AI and replay never read it.
const CANOPUS_INFANTRY := "canopus/models/unit_Infantry_Light_A.FBX"
## Job change #122 step 3: Canopus buildings, art look "new" only (kind -> [file, fit size]).
const CANOPUS_BUILDINGS := {
	"hq": ["canopus/models/struct_Construction_Yard_A.FBX", 8.0],
	"power": ["canopus/models/struct_Windtrap_A.FBX", 5.0],
	"refinery": ["canopus/models/struct_Refinery_A.FBX", 7.6],
	"barracks": ["canopus/models/struct_Barracks_A.FBX", 6.2],
	"factory": ["canopus/models/struct_Factory_Light_A.FBX", 8.0],
}
## Job change #122 step 3b2: Canopus turrets. Each FBX is Base > Mount > Weapon with the model origin on
## the turning axis (barrel toward +z, y up). kind -> [file, fit size, muzzle in model units].
const CANOPUS_TURRETS := {
	"turret": ["canopus/models/struct_Turret_Gun_A.FBX", 2.8, Vector3(0, 6.0, 3.2)],
	"bunker": ["canopus/models/struct_Turret_Missile_A.FBX", 2.8, Vector3(0, 5.9, 1.0)],
}
const CANOPUS_TANK := "canopus/models/unit_Tank_Combat_A.FBX"
const CANOPUS_HARVESTER := "canopus/models/unit_Harvester_A.FBX"
# Job change #122 step 2e: the same pack's light vehicles and the air transport (scout, buggy, air scout).
const CANOPUS_TRIKE := "canopus/models/unit_Trike_A.FBX"
const CANOPUS_QUAD := "canopus/models/unit_Quad_A.FBX"
const CANOPUS_CARYALL := "canopus/models/unit_Caryall_A.FBX"


## Set by the art test to switch looks in one process; "" means use the env var or the saved switch.
static var look_override := ""


static func art_look() -> String:
	if look_override != "":
		return look_override
	var env := OS.get_environment("SHARDFALL_ART")
	return env if env != "" else G.Features.art_look()


static func _load(path: String) -> Dictionary:
	if _res.has(path):
		return _res[path]
	var out := {}
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is PackedScene or r is Mesh:
			var n := _inst(r)
			out = {"res": r, "aabb": _aabb(n, Transform3D.IDENTITY)}
			n.free()
	if out.is_empty() and path.contains("canopus/"):
		# Job change #122 hardening: a failed Canopus load is NOT cached (the file may finish
		# importing while the game runs). One log line and one HUD message per path.
		if not _warned.has(path):
			_warned[path] = true
			print("Art look new: Canopus model failed to load (%s)" % path)
			if G.hud != null:
				G.hud.message("Art look: a Canopus model failed to load, so that unit uses the classic look.", Color(1.0, 0.7, 0.4))
		return out
	_res[path] = out
	return out


## Places a model file on the ground at pos, centered, scaled so its footprint (or height)
## equals fit. tc != null tints it in team colors. Returns null if the file is missing.
static func model(parent: Node3D, path: String, fit: float, pos: Vector3, rot_y: float = 0.0, tc = null, by_height: bool = false) -> Node3D:
	var info := _load("res://assets/" + path)
	if info.is_empty():
		return null
	var bb: AABB = info["aabb"]
	var dim := bb.size.y if by_height else maxf(bb.size.x, bb.size.z)
	var s := fit / maxf(dim, 0.001)
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	parent.add_child(holder)
	var n := _inst(info["res"])
	n.scale = Vector3.ONE * s
	var c := bb.get_center()
	n.position = Vector3(-c.x, -bb.position.y, -c.z) * s
	holder.add_child(n)
	if path.begins_with("canopus/models/env_"):
		paint_all(n, _env_mat())   # the FBX points at a missing .psd: use the pack's cliff/rock atlas
	if tc != null:
		# Job change #122 step 2c: Canopus models paint their team region red in the texture,
		# so that region is masked to the team colour instead of being multiplied.
		_tint(n, tc, path.begins_with("canopus/"))
	return holder


static func _tint(n: Node, tc: Color, mask: bool = false) -> void:
	if n is MeshInstance3D and n.mesh != null:
		for i in n.mesh.get_surface_count():
			var m = n.get_active_material(i)
			if m is StandardMaterial3D:
				var nm = _tinted(m, tc, mask)
				if nm != null:
					n.set_surface_override_material(i, nm)
	for c in n.get_children():
		_tint(c, tc, mask)


## Space-kit "metal" parts become the team color; textured models get a team wash.
static func _tinted(m: StandardMaterial3D, tc: Color, mask: bool = false):
	var key := "%d|%s|%s" % [m.get_instance_id(), tc.to_html(), str(mask)]
	if _tints.has(key):
		return _tints[key]
	var nm = null
	if m.resource_name == "metal":
		nm = m.duplicate()
		nm.albedo_color = tc
	elif m.albedo_texture != null and mask:
		nm = _team_mask_material(m, tc)
	elif m.albedo_texture != null and tc.is_equal_approx(FIELD_BODY):
		# Job change #12c: the field look greys the texture first, so its green helmet and tan
		# shorts take the olive tint instead of staying green.
		nm = _field_material(m, tc)
	elif m.albedo_texture != null:
		nm = m.duplicate()
		nm.albedo_color = m.albedo_color * tc.lerp(Color.WHITE, 0.4)
	_tints[key] = nm
	return nm


static var _field_shader: Shader = null
static var _mask_shader: Shader = null


## Job change #122 step 2c: red-dominant texels (the Canopus team region) take the team colour,
## keeping their shading (luminance); all other texels keep the texture. Colour-only, no sim effect.
static func _team_mask_material(m: StandardMaterial3D, tc: Color) -> ShaderMaterial:
	if _mask_shader == null:
		_mask_shader = Shader.new()
		_mask_shader.code = """shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float mask = clamp((c.r - max(c.g, c.b)) * 3.0, 0.0, 1.0);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(c, vec3(l) * tint.rgb, mask);
	ROUGHNESS = 0.6;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _mask_shader
	sm.set_shader_parameter("albedo_tex", m.albedo_texture)
	sm.set_shader_parameter("tint", m.albedo_color * tc)
	return sm


## A spatial shader that mixes the texture toward grey (0.85) and then multiplies by the tint.
static func _field_material(m: StandardMaterial3D, tc: Color) -> ShaderMaterial:
	if _field_shader == null:
		_field_shader = Shader.new()
		_field_shader.code = """shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(c, vec3(l), 0.85) * tint.rgb;
	ROUGHNESS = 0.7;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _field_shader
	sm.set_shader_parameter("albedo_tex", m.albedo_texture)
	sm.set_shader_parameter("tint", m.albedo_color * tc)
	return sm


## Job change #12: trooper looks. Pick one with TROOPER_LOOK; "classic" is the old look (restore it by
## setting the constant back). SHARDFALL_TROOPER_LOOK=<name> overrides it, for the look screenshots only.
## "fit" is the model height in metres; "gun" puts the Kenney rifle in the right hand; "muted" tones the
## team colour down to an olive-grey wash so troopers read as soldiers, not toys.
const TROOPER_LOOK := "field"
const TROOPER_LOOKS := {
	"classic": {"trooper": "chars/character-soldier.glb", "rocket": "chars/character-raider.glb", "fit": 1.75, "gun": false, "muted": false},
	"male": {"trooper": "chars/character-male-e.glb", "rocket": "chars/character-male-e.glb", "fit": 1.85, "gun": true, "muted": true},
	"robot": {"trooper": "chars/character-robot.glb", "rocket": "chars/character-robot.glb", "fit": 1.8, "gun": true, "muted": true},
	"soldier": {"trooper": "chars/character-soldier.glb", "rocket": "chars/character-soldier.glb", "fit": 1.9, "gun": true, "muted": true},
	# Job change #12b: human palette (olive drab body, dark helmet, team colour only as a small armband).
	"field": {"trooper": "chars/character-soldier.glb", "rocket": "chars/character-soldier.glb", "fit": 1.9, "gun": true, "muted": true, "field": true},
}
## Job change #12b: olive/khaki body wash for the "field" look. No teal or cyan on the body.
const FIELD_BODY := Color(0.36, 0.35, 0.24)
static var _shadow_mat: StandardMaterial3D = null


static func trooper_look() -> String:
	var env := OS.get_environment("SHARDFALL_TROOPER_LOOK")
	if env != "" and TROOPER_LOOKS.has(env):
		return env
	return TROOPER_LOOK


## Team colour for the trooper look: muted for the new looks, the plain team colour for "classic".
static func trooper_tint(tc: Color, look: String) -> Color:
	if not bool(TROOPER_LOOKS[look]["muted"]):
		return tc
	if bool(TROOPER_LOOKS[look].get("field", false)):
		return FIELD_BODY
	return tc.lerp(Color(0.3, 0.34, 0.26), 0.5)


## A flat dark disc under a unit, so it sits on the ground instead of floating.
static func blob_shadow(parent: Node3D, radius: float) -> void:
	if _shadow_mat == null:
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.albedo_color = Color(0, 0, 0, 0.35)
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyl(parent, radius, 0.02, Vector3(0, 0.02, 0), _shadow_mat)


## Job change #12e: the team armband for the field look, scaled to the model height (fit, in metres).
## Same spot as the trooper's armband (session 271 size), so every infantry reads the same way.
static func field_armband(body: Node3D, tc: Color, fit: float) -> void:
	if trooper_look() != "field":
		return
	var s := fit / 1.9
	box(body, Vector3(0.26, 0.22, 0.26) * s, Vector3(-0.3, 1.25, 0.0) * s, mat(tc, 0.2, 0.6))


const NEW_KIT_KINDS := ["medic", "sniper", "spy", "bomber", "lure", "sensor", "mortar", "hunter"]

## Role kit-bashes: a Canopus infantry/trike/quad body plus ArtKit-style parts so each role has its own
## silhouette. Returns {} when the base model is missing (caller falls back to the classic builders).
static func _new_kit(body: Node3D, kind: String, tc: Color, dark_m: Material, steel_m: Material) -> Dictionary:
	var out := {}
	var glow := func(c: Color) -> StandardMaterial3D: return mat(c, 0.1, 0.4, 2.0)
	match kind:
		"medic", "sniper", "spy", "bomber", "lure":
			var h: float = {"medic": 1.9, "sniper": 2.1, "spy": 1.9, "bomber": 1.9, "lure": 1.7}[kind]
			var tint := tc
			if kind == "spy":
				tint = Color(0.22, 0.22, 0.28).lerp(tc, 0.25)
			if model(body, CANOPUS_INFANTRY, h, Vector3.ZERO, 0.0, tint, true) == null:
				return {}
			blob_shadow(body, 0.4)
			match kind:
				"medic":   # pale pack with a red cross on the back, visible from behind and above
					var white := mat(Color(0.85, 0.86, 0.8), 0.1, 0.7)
					var red := mat(Color(0.8, 0.12, 0.12), 0.1, 0.6, 0.4)
					box(body, Vector3(0.6, 0.7, 0.35), Vector3(0, 1.1, -0.38), white)
					box(body, Vector3(0.42, 0.1, 0.05), Vector3(0, 1.15, -0.57), red)
					box(body, Vector3(0.1, 0.42, 0.05), Vector3(0, 1.15, -0.57), red)
					box(body, Vector3(0.5, 0.06, 0.5), Vector3(0, 1.98, 0), white)   # helmet-top cross patch
				"sniper":   # long rifle + scope + cyan lens
					box(body, Vector3(0.1, 0.12, 1.5), Vector3(0.3, 1.1, 0.5), dark_m)
					box(body, Vector3(0.13, 0.13, 0.3), Vector3(0.3, 1.25, 0.35), steel_m)
					box(body, Vector3(0.1, 0.1, 0.04), Vector3(0.3, 1.25, 0.2), glow.call(Color(0.3, 0.9, 1.0)))
					out["muzzle"] = marker(body, Vector3(0.3, 1.1, 1.3))
				"spy":   # dark hood, cyan visor line
					box(body, Vector3(0.4, 0.1, 0.05), Vector3(0, 1.72, 0.22), glow.call(Color(0.3, 0.9, 1.0)))
				"bomber":   # bulky dark charge pack with a hot orange core
					box(body, Vector3(0.75, 0.65, 0.4), Vector3(0, 1.05, -0.4), dark_m)
					ball(body, 0.17, Vector3(0, 1.05, -0.62), glow.call(Color(1.0, 0.45, 0.1)), 8)
					box(body, Vector3(0.78, 0.08, 0.42), Vector3(0, 1.25, -0.4), mat(tc, 0.2, 0.6))
				"lure":   # tall pole with a yellow beacon
					cyl(body, 0.03, 1.2, Vector3(0.25, 1.9, -0.2), steel_m)
					ball(body, 0.15, Vector3(0.25, 2.55, -0.2), glow.call(Color(1.0, 0.85, 0.2)), 8)
			if not out.has("muzzle") and kind in ["medic", "spy", "bomber", "lure"]:
				out["muzzle"] = marker(body, Vector3(0, 1.0, 0.5))
		"sensor":   # small quad hull + tall mast with a tilted dish and a blinking-green core
			if model(body, CANOPUS_QUAD, 1.9, Vector3.ZERO, 0.0, tc) == null:
				return {}
			cyl(body, 0.06, 1.4, Vector3(0, 1.4, 0), steel_m)
			cyl(body, 0.55, 0.08, Vector3(0, 2.15, 0), steel_m, Vector3(0.5, 0, 0), 0.15)
			ball(body, 0.1, Vector3(0, 2.05, 0.2), glow.call(Color(0.4, 1.0, 0.5)), 6)
		"mortar":   # long low hull, base plate and a steep tube: the tallest thing in its silhouette
			if model(body, CANOPUS_QUAD, 3.2, Vector3.ZERO, 0.0, tc) == null:
				return {}
			var mt := marker(body, Vector3(0, 1.2, -0.2))
			box(mt, Vector3(1.1, 0.25, 1.1), Vector3(0, 0.0, 0), dark_m)
			cyl(mt, 0.3, 2.1, Vector3(0, 0.75, 0.55), steel_m, Vector3(-1.0, 0, 0))
			cyl(mt, 0.36, 0.2, Vector3(0, 1.45, 1.25), dark_m, Vector3(-1.0, 0, 0))
			out["turret"] = mt
			out["muzzle"] = marker(mt, Vector3(0, 1.5, 1.35))
		"hunter":   # trike hull stretched long, orange side stripe, rocket pod
			if model(body, CANOPUS_TRIKE, 2.7, Vector3.ZERO, 0.0, tc) == null:
				return {}
			for sx in [-1.0, 1.0]:
				box(body, Vector3(0.06, 0.12, 1.6), Vector3(0.62 * sx, 0.75, 0), glow.call(Color(1.0, 0.5, 0.1)))
			var pod := marker(body, Vector3(0, 1.2, 0.1))
			box(pod, Vector3(0.5, 0.28, 0.6), Vector3.ZERO, steel_m)
			for px in [-0.12, 0.12]:
				cyl(pod, 0.07, 0.4, Vector3(px, 0.0, 0.45), dark_m, Vector3(PI / 2, 0, 0))
			out["turret"] = pod
			out["muzzle"] = marker(pod, Vector3(0, 0, 0.7))
	return out


static func build_unit(root: Node3D, kind: String, tc: Color) -> Dictionary:
	var body := Node3D.new()
	root.add_child(body)
	var dark_m := mat(DARK, 0.4, 0.6)
	var steel_m := mat(STEEL, 0.6, 0.4)
	var out := {"body": body}
	var ok = null
	# Job change #12e: the other infantry use the same field palette as the trooper (olive body,
	# small team armband). Other looks keep the plain team colour.
	var inf_tc := FIELD_BODY if trooper_look() == "field" else tc
	# Job visual #155 step 4b: role kit-bashes on Canopus hulls (Art look = new only).
	if art_look() == "new" and NEW_KIT_KINDS.has(kind):
		var kit := _new_kit(body, kind, tc, dark_m, steel_m)
		if not kit.is_empty():
			out.merge(kit)
			return out
	match kind:
		"trooper", "rocket":
			# Job change #12: the look comes from TROOPER_LOOKS. Rockets keep the launcher tube.
			var look := trooper_look()
			var spec: Dictionary = TROOPER_LOOKS[look]
			var who: String = spec["trooper"] if kind == "trooper" else spec["rocket"]
			# Step 2e: the rocket trooper uses the same Canopus body; its launcher tube is added below.
			if art_look() == "new":
				ok = model(body, CANOPUS_INFANTRY, 2.0, Vector3.ZERO, 0.0, tc, true)
				if ok == null:   # Canopus failed to load: fall back to the classic body
					ok = model(body, who, float(spec["fit"]), Vector3.ZERO, 0.0, trooper_tint(tc, look), true)
			else:
				ok = model(body, who, float(spec["fit"]), Vector3.ZERO, 0.0, trooper_tint(tc, look), true)
			if look != "classic":
				blob_shadow(body, 0.42)
			if bool(spec.get("field", false)):
				# Team mark: a small armband on the left upper arm, the only team-coloured part.
				# Session 271: enlarged (was 0.2 x 0.16 x 0.2) so the team colour reads at game zoom.
				box(body, Vector3(0.26, 0.22, 0.26), Vector3(-0.3, 1.25, 0.0), mat(tc, 0.2, 0.6))
			if kind == "rocket":
				cyl(body, 0.12, 1.1, Vector3(0.3, 1.35, 0.05), mat(Color(0.35, 0.4, 0.25)), Vector3(PI / 2, 0, 0))
				out["muzzle"] = marker(body, Vector3(0.3, 1.35, 0.65))
			elif spec["gun"] and not (art_look() == "new" and kind == "trooper"):
				# The Kenney rifle model in the right hand; the box below is the fallback if it is missing.
				var rifle = model(body, "chars/weapon-shooter.glb", 0.8, Vector3(0.3, 0.95, 0.4), 0.0, trooper_tint(tc, look))
				if rifle == null:
					box(body, Vector3(0.1, 0.12, 0.8), Vector3(0.3, 0.85, 0.35), dark_m)
				out["muzzle"] = marker(body, Vector3(0.3, 0.95, 0.95))
			else:
				box(body, Vector3(0.1, 0.12, 0.8), Vector3(0.3, 0.85, 0.35), dark_m)
				out["muzzle"] = marker(body, Vector3(0.3, 0.85, 0.8))
		"bomber":
			# Change #42: a soldier with a dark charge pack and a red fuse ball.
			ok = model(body, "chars/character-soldier.glb", 1.6, Vector3.ZERO, 0.0, inf_tc, true)
			field_armband(body, tc, 1.6)
			box(body, Vector3(0.5, 0.45, 0.25), Vector3(0, 1.0, -0.3), dark_m)
			ball(body, 0.12, Vector3(0.0, 1.45, -0.3), mat(Color(0.9, 0.2, 0.1), 0.2, 0.5, 0.6), 8)
			out["muzzle"] = marker(body, Vector3(0, 1.0, 0.5))
		"sniper":
			# Change #44: a soldier with a long rifle and a small scope.
			ok = model(body, "chars/character-soldier.glb", 1.75, Vector3.ZERO, 0.0, inf_tc, true)
			field_armband(body, tc, 1.75)
			box(body, Vector3(0.1, 0.12, 1.2), Vector3(0.3, 1.0, 0.2), dark_m)
			box(body, Vector3(0.12, 0.12, 0.25), Vector3(0.3, 1.15, 0.1), steel_m)
			out["muzzle"] = marker(body, Vector3(0.3, 1.0, 0.8))
		"lure":
			# Change #46: a light soldier with a bright beacon on a pole, so the owner can tell it apart.
			ok = model(body, "chars/character-soldier.glb", 1.3, Vector3.ZERO, 0.0, inf_tc, true)
			field_armband(body, tc, 1.3)
			ball(body, 0.14, Vector3(0.0, 1.5, 0.0), mat(Color(1.0, 0.85, 0.2), 0.2, 0.5, 0.6), 8)
		"scout":
			# Step 2e: the Canopus trike behind the art look switch; classic keeps the soldier.
			if art_look() == "new":
				ok = model(body, CANOPUS_TRIKE, 2.2, Vector3.ZERO, 0.0, tc)
			if ok == null:
				ok = model(body, "chars/character-soldier.glb", 1.3, Vector3.ZERO, 0.0, inf_tc, true)
				field_armband(body, tc, 1.3)
		"airscout":
			# Step 2e: the Canopus Caryall behind the art look switch. Classic has no build_unit
			# case, so it falls through to the primitive air scout as before.
			if art_look() == "new":
				ok = model(body, CANOPUS_CARYALL, 2.2, Vector3(0, 0.9, 0), 0.0, tc)
		"buggy":
			if art_look() == "new":
				ok = model(body, CANOPUS_QUAD, 2.7, Vector3.ZERO, 0.0, tc)
			if ok == null:
				ok = model(body, "cars/race-future.glb", 2.7, Vector3.ZERO, 0.0, tc)
			var gun := marker(body, Vector3(0, 1.0, -0.3))
			box(gun, Vector3(0.35, 0.3, 0.4), Vector3.ZERO, steel_m)
			box(gun, Vector3(0.1, 0.1, 0.9), Vector3(0, 0, 0.55), dark_m)
			out["turret"] = gun
			out["muzzle"] = marker(gun, Vector3(0, 0, 1.0))
		"tank":
			var canopus_tank := art_look() == "new"
			ok = model(body, CANOPUS_TANK if canopus_tank else "td/enemy-ufo-b.glb", 3.2, Vector3(0, 0.15, 0), 0.0, tc)
			if ok == null and canopus_tank:
				canopus_tank = false
				ok = model(body, "td/enemy-ufo-b.glb", 3.2, Vector3(0, 0.15, 0), 0.0, tc)
			var tur := marker(body, Vector3(0, 1.75, 0))
			if not canopus_tank:
				model(tur, "td/weapon-cannon.glb", 1.9, Vector3.ZERO, 0.0, tc)
			out["turret"] = tur
			out["muzzle"] = marker(tur, Vector3(0, 0.8, 1.4))
		"harvester":
			# Job change #122 step 2d: the Canopus harvester behind the art look switch.
			var canopus_harv := art_look() == "new"
			ok = model(body, CANOPUS_HARVESTER if canopus_harv else "cars/tractor-shovel.glb", 3.9, Vector3.ZERO, 0.0, tc)
			if ok == null and canopus_harv:
				ok = model(body, "cars/tractor-shovel.glb", 3.9, Vector3.ZERO, 0.0, tc)
			var cargo := marker(body, Vector3(0, 1.55, -1.45))
			box(cargo, Vector3(1.3, 0.6, 0.9), Vector3(0, 0.3, 0), mat(SHARD, 0.1, 0.2, 2.5))
			out["cargo"] = cargo
	if ok == null:
		body.queue_free()
		return _prim_unit(root, kind, tc)
	return out


## Builds a turret from one FBX placed twice: a fixed copy with the Mount hidden, and a "head" copy
## (Base mesh removed) that building.gd turns. Returns {} if the file is missing (classic fallback).
static func _canopus_turret(root: Node3D, spec: Array, tc: Color) -> Dictionary:
	var base := model(root, spec[0], spec[1], Vector3.ZERO, 0.0, tc)
	if base == null:
		return {}
	var bmount := _named(base, "_Mount")
	if bmount != null:
		bmount.visible = false
	var pivot := Node3D.new()
	root.add_child(pivot)
	var hh := model(pivot, spec[0], spec[1], Vector3.ZERO, 0.0, tc)
	var inner: Node3D = base.get_child(0)
	# model() centres the footprint; the turning axis is the model origin, so move the pivot there.
	var axis := Vector3(inner.position.x, 0.0, inner.position.z)
	pivot.position = axis
	hh.position = -axis
	var hbase := _named(hh, "_Base")
	if hbase is MeshInstance3D:
		hbase.mesh = null
	var info := _load("res://assets/" + spec[0])
	var bb: AABB = info["aabb"]
	var s: float = float(spec[1]) / maxf(maxf(bb.size.x, bb.size.z), 0.001)
	var m := marker(pivot, spec[2] * s + Vector3(0, 0, 0))
	return {"head": pivot, "muzzle": m}


static func _named(n: Node, suffix: String) -> Node3D:
	if n.name.ends_with(suffix) and n is Node3D:
		return n
	for c in n.get_children():
		var r := _named(c, suffix)
		if r != null:
			return r
	return null


## #155 step 4d: small generated props beside Canopus buildings (display only, no collision, no rng).
static func _base_props(root: Node3D, kind: String, size: float) -> void:
	var e := size * 0.5 + 0.8
	var items := []   # [mesh, position, yaw]
	match kind:
		"hq":
			items = [[ArtKit.antenna_mesh(4.5), Vector3(e, 0.1, -e + 1.0), 0.0], [ArtKit.crate_mesh(), Vector3(-e, 0.1, e - 1.5), 0.3]]
		"refinery":
			items = [[ArtKit.barrel_mesh(), Vector3(e - 0.6, 0.1, -e), 0.0], [ArtKit.barrel_mesh(), Vector3(e - 1.5, 0.1, -e - 0.2), 0.0], [ArtKit.barrel_mesh(0.4, 0.8), Vector3(e - 1.0, 0.1, -e + 0.8), 0.0]]
		"power":
			items = [[ArtKit.antenna_mesh(3.0), Vector3(e - 0.3, 0.1, e - 0.3), 0.0]]
		"barracks":
			items = [[ArtKit.crate_mesh(), Vector3(e - 0.3, 0.1, e - 0.5), 0.2], [ArtKit.crate_mesh(0.7), Vector3(e - 1.3, 0.1, e - 0.3), -0.4]]
		"factory":
			items = [[ArtKit.crate_mesh(1.1), Vector3(-e + 0.2, 0.1, e - 0.6), 0.1], [ArtKit.barrel_mesh(), Vector3(-e + 1.5, 0.1, e - 0.3), 0.0]]
	for it in items:
		var mi := MeshInstance3D.new()
		mi.mesh = it[0]
		mi.material_override = ArtKit.vertex_material()
		mi.position = it[1]
		mi.rotation.y = it[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)


static func build_building(root: Node3D, kind: String, tc: Color) -> Dictionary:
	var steel_m := mat(STEEL, 0.6, 0.4)
	var out := {}
	var ok = null
	if art_look() == "new" and CANOPUS_BUILDINGS.has(kind):
		var cb: Array = CANOPUS_BUILDINGS[kind]
		# #155 step 3: a Canopus foundation slab under the building (display only) and a silo beside the refinery.
		var slab := model(root, "canopus/models/struct_Slab_3x3_A.FBX", cb[1] * 1.05, Vector3(0, 0.02, 0))
		if slab != null:
			paint_all(slab, ArtPalette.mat(ArtPalette.STEEL_MID))   # palette steel, not the atlas's bright white
		if model(root, cb[0], cb[1], Vector3.ZERO, 0.0, tc) != null:
			if kind == "refinery":
				model(root, "canopus/models/struct_Silo_A.FBX", 2.6, Vector3(-3.9, 0.1, -2.6), 0.0, tc)
			_base_props(root, kind, cb[1])
			return out
	if art_look() == "new" and CANOPUS_TURRETS.has(kind):
		var ct := _canopus_turret(root, CANOPUS_TURRETS[kind], tc)
		if not ct.is_empty():
			return ct
	match kind:
		"hq":
			ok = model(root, "space/metalTileLarge.obj", 7.8, Vector3.ZERO)
			model(root, "space/stationLarge.obj", 5.4, Vector3(-0.9, 0.3, -0.6), 0.0, tc)
			var dish := marker(root, Vector3(2.3, 0.3, 2.3))
			model(dish, "space/satelliteDish.obj", 3.0, Vector3.ZERO, 0.0, tc)
			out["spin"] = dish
		"power":
			ok = model(root, "space/metalTileLarge.obj", 5.8, Vector3.ZERO)
			for sx in [-1.0, 1.0]:
				model(root, "space/barrel.obj", 3.6, Vector3(1.3 * sx, 0.25, -0.6), 0.0, tc, true)
				cyl(root, 0.75, 0.3, Vector3(1.3 * sx, 4.0, -0.6), mat(Color(0.4, 0.9, 1.0), 0.0, 0.3, 3.0))
			model(root, "space/console.obj", 2.4, Vector3(0, 0.25, 1.7), PI, tc)
		"refinery":
			ok = model(root, "space/buildingCorridor.obj", 4.8, Vector3(-1.4, 0, -0.6), PI / 2, tc)
			cyl(root, 1.3, 5.0, Vector3(2.4, 2.5, -1.0), steel_m)
			ball(root, 1.3, Vector3(2.4, 5.0, -1.0), steel_m)
			box(root, Vector3(3.4, 0.2, 2.2), Vector3(1.6, 0.1, 2.0), mat(Color(0.85, 0.7, 0.15), 0.1, 0.8))
			model(root, "space/rocksTallOre.obj", 1.8, Vector3(-3.4, 0, 1.8))
		"barracks":
			ok = model(root, "space/buildingCorner.obj", 5.4, Vector3.ZERO, 0.0, tc)
		"factory":
			ok = model(root, "space/buildingOpen.obj", 7.4, Vector3(0, 0, -0.4), 0.0, tc)
		"bunker":
			ok = model(root, "td/tower-round-bottom-a.glb", 2.8, Vector3.ZERO)
			var bhead := marker(root, Vector3(0, 1.2, 0))
			model(bhead, "td/weapon-cannon.glb", 1.4, Vector3.ZERO, 0.0, tc)
			out["head"] = bhead
			out["muzzle"] = marker(bhead, Vector3(0, 0.5, 1.0))
		"popup":
			ok = model(root, "td/tower-round-bottom-a.glb", 2.4, Vector3.ZERO)
			var phead := marker(root, Vector3(0, 1.4, 0))
			model(phead, "td/weapon-cannon.glb", 1.6, Vector3.ZERO, 0.0, tc)
			out["head"] = phead
			out["muzzle"] = marker(phead, Vector3(0, 0.6, 1.2))
		"turret":
			ok = model(root, "td/tower-round-bottom-a.glb", 3.4, Vector3.ZERO)
			var head := marker(root, Vector3(0, 2.0, 0))
			model(head, "td/weapon-cannon.glb", 2.2, Vector3.ZERO, 0.0, tc)
			out["head"] = head
			out["muzzle"] = marker(head, Vector3(0, 0.9, 1.6))
	if ok == null:
		for c in root.get_children():
			c.queue_free()
		return _prim_building(root, kind, tc)
	return out
