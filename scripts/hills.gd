# Shardfall - GPL-3.0-or-later
extends RefCounted
## Change #57 step 1: one high-ground plateau per harvest area.
## A plateau is a disc of level-2 cells, ringed by solid cliff cells, with ONE ramp gap (level-1 cells)
## on the side facing its field. It overlooks the field but does not wall it off.
## Opt-in with SHARDFALL_HILLS=1 for now; the AI and the rules come in later steps.
## Every step checks that both bases still reach every field, and that the plateau has exactly one way in.

const AP = preload("res://scripts/art_palette.gd")
const Models = preload("res://scripts/models.gd")
const CLIFFS := ["env_Desert_Cliff_A", "env_Desert_Cliff_B", "env_Desert_Cliff_C", "env_Desert_Cliff_D"]
const CLIFF_STEP := 0.42   # radians between cliff pieces on the ring (about 3.6 m at the ring)
const CLIFF_R := 8.6       # metres from the plateau centre (between top edge and ring)
const CLIFF_H := 3.4       # visual height of one piece
const CLIFF_TINT := Color(0.55, 0.47, 0.40)   # darkens the pale cliff atlas so it sits in the palette (ROCK range)
const RADIUS := 4          # plateau radius in cells (8 m)
const RING := 5            # outer edge of the cliff ring in cells (10 m)
const OFFSET := 10.0       # plateau centre distance from its field, in cells (20 m)
const RAMP_MID := 4.5      # the ramp sits on the ring, this far from the plateau centre
const RAMP_REACH := 1.2    # ramp cells lie within this many cells of the ramp point
const BASE_CLEAR := 6.0    # keep plateaus at least this many cells from a base
const TOP_LEVEL := 2
const RAMP_LEVEL := 1
const HEIGHT := 2.8        # visual height of a plateau top in metres (the sim stays flat 2D cells)
const SLOPE_IN := 3.5      # ramp slope: full height up to this many cells from the centre...
const SLOPE_OUT := 6.0     # ...and down to ground level here
const TOP_TINT := Color(0.46, 0.34, 0.15)    # #172 plateau top: a deep warm gold (the sun washes light colours out)
const RIM_TINT := Color(0.78, 0.66, 0.36)    # lighter edge just inside the cliff
const RAMP_TINT := Color(0.80, 0.58, 0.24)   # amber ramp, matches the old amber ramp strips
const SUB := 6             # mesh vertices per cell
const DIRS4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## Places one plateau per field (fields and bases are cell coordinates). Returns the plans that fitted.
static func make(fields: Array, bases: Array, rng: RandomNumberGenerator) -> Array:
	var made: Array = []
	# Fairness (team-neutral map): fields come as [centre, f1, mirror f1, f2, mirror f2, ...]. Each pair gets a
	# plateau and its exact point mirror, so both sides have the same hills. The centre field gets none.
	for i in range(1, fields.size() - 1, 2):
		var start := rng.randi() % 8
		for k in 8:
			var p := plan(fields[i], (start + k) % 8, bases)
			if p.is_empty():
				continue
			var q := mirror_plan(p, fields[i + 1])
			if _overlaps(p, q):
				continue
			var changes := apply(p)
			changes.append_array(apply(q))
			if single_ramp(p) and single_ramp(q) and connected(bases, fields):
				made.append(p)
				made.append(q)
				break
			revert(changes)
	return made


## Point mirror of a plateau plan through the map centre (cell i -> N-1-i).
static func mirror_plan(p: Dictionary, field: Vector2i) -> Dictionary:
	var q := {"field": field, "hill": _mir(p["hill"]), "levelable": p.get("levelable", true), "integrity": 100.0}
	for key in ["top", "ramp", "ring"]:
		var cells: Array = []
		for c in p[key]:
			cells.append(_mir(c))
		q[key] = cells
	return q


static func _mir(c: Vector2i) -> Vector2i:
	return Vector2i(G.N - 1 - c.x, G.N - 1 - c.y)


static func _overlaps(p: Dictionary, q: Dictionary) -> bool:
	var seen := {}
	for key in ["top", "ramp", "ring"]:
		for c in p[key]:
			seen[c] = true
	for key in ["top", "ramp", "ring"]:
		for c in q[key]:
			if seen.has(c):
				return true
	return false


## One candidate plateau for a field, placed in one of 8 directions (dir 0..7). {} if it does not fit.
static func plan(field: Vector2i, dir_index: int, bases: Array) -> Dictionary:
	var a := TAU * float(dir_index) / 8.0
	var dir := Vector2(cos(a), sin(a))
	var hill := Vector2i(roundi(field.x + dir.x * OFFSET), roundi(field.y + dir.y * OFFSET))
	var rp := Vector2(hill) - dir * RAMP_MID  # ramp point faces the field (the field is in direction -dir)
	var top: Array = []
	var ramp: Array = []
	var ring: Array = []
	for x in range(hill.x - RING, hill.x + RING + 1):
		for y in range(hill.y - RING, hill.y + RING + 1):
			var c := Vector2i(x, y)
			var d := Vector2(c - hill).length()
			if d > RING:
				continue
			if not G.astar.is_in_boundsv(c) or G.crystal_cells.has(c) or _near_base(c, bases):
				return {}
			if d <= RADIUS:
				top.append(c)
			elif Vector2(c).distance_to(rp) <= RAMP_REACH:
				ramp.append(c)
			else:
				ring.append(c)
	if top.size() < 20 or ramp.size() < 2:
		return {}
	# Change #23: the cliff ring can be levelled by siege fire (scripts/levelling.gd).
	return {"field": field, "hill": hill, "top": top, "ramp": ramp, "ring": ring, "levelable": true, "integrity": 100.0}


static func _near_base(c: Vector2i, bases: Array) -> bool:
	for b in bases:
		if Vector2(c).distance_to(Vector2(b)) < BASE_CLEAR:
			return true
	return false


## Writes the plateau into the grid: top and ramp open with a level, the cliff ring solid.
## Returns the old state of every touched cell so revert() can undo it.
static func apply(p: Dictionary) -> Array:
	var changes: Array = []
	for c in p["top"] + p["ramp"] + p["ring"]:
		changes.append([c, G.astar.is_point_solid(c), int(G.terrain_level.get(c, -1))])
	for c in p["top"]:
		G.set_solid(c, Vector2i.ONE, false)
		G.terrain_level[c] = TOP_LEVEL
	for c in p["ramp"]:
		G.set_solid(c, Vector2i.ONE, false)
		G.terrain_level[c] = RAMP_LEVEL
	for c in p["ring"]:
		G.set_solid(c, Vector2i.ONE, true)
		G.terrain_level.erase(c)
	return changes


static func revert(changes: Array) -> void:
	for i in range(changes.size() - 1, -1, -1):
		var ch: Array = changes[i]
		G.set_solid(ch[0], Vector2i.ONE, ch[1])
		if ch[2] < 0:
			G.terrain_level.erase(ch[0])
		else:
			G.terrain_level[ch[0]] = ch[2]


## Flood fill over open cells from start; cells in blocked are walls for this search.
static func reach(start: Vector2i, blocked: Dictionary) -> Dictionary:
	var seen := {start: true}
	var todo: Array = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in DIRS4:
			var n: Vector2i = c + d
			if seen.has(n) or blocked.has(n) or not G.is_open(n):
				continue
			seen[n] = true
			todo.append(n)
	return seen


## True when the plateau has exactly one way in: with the ramp blocked nothing leaks out of it,
## and with the ramp open the field can walk up to the top.
static func single_ramp(p: Dictionary) -> bool:
	var blocked := {}
	for c in p["ramp"]:
		blocked[c] = true
	for c in reach(p["hill"], blocked):
		if Vector2(c - p["hill"]).length() > RADIUS + 0.01:
			return false
	return reach(p["field"], {}).has(p["hill"])


## True when the first base reaches the other base and every field. A base cell may be solid (its
## building is placed after the map), so a base counts as reached when a cell next to it is reached.
static func connected(bases: Array, fields: Array) -> bool:
	var seen := reach(bases[0], {})
	for b in bases:
		if not _touches(seen, b):
			return false
	for f in fields:
		if not _touches(seen, f):
			return false
	return true


static func _touches(seen: Dictionary, c: Vector2i) -> bool:
	if seen.has(c):
		return true
	for d in DIRS4:
		if seen.has(c + d):
			return true
	return false


## Change #57 step 2: draw the plateau top (lighter disc) and each ramp cell (amber strip) so the player can see
## the high ground. Visual only: the levels and solid cells are set by apply(). Flat ground, so no height is drawn.
static func draw(parent: Node3D, plans: Array) -> void:
	for p in plans:
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = (RADIUS + 0.5) * G.CELL
		cm.bottom_radius = cm.top_radius
		cm.height = 0.02
		disc.mesh = cm
		disc.material_override = _mat(Color(0.62, 0.58, 0.42, 0.35))
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc.position = G.cell_center(p["hill"]) + Vector3(0, 0.03, 0)
		parent.add_child(disc)
		for c in p["ramp"]:
			var strip := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(G.CELL, 0.04, G.CELL)
			strip.mesh = bm
			strip.material_override = _mat(Color(0.95, 0.7, 0.2, 0.6))
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			strip.position = G.cell_center(c) + Vector3(0, 0.04, 0)
			parent.add_child(strip)


## Change #57 step 3: the plateau top that belongs to the field a position is at (within 8 cells = 16 m),
## or Vector3.INF when that field has no plateau. Used by the AI to claim high ground when a field is attacked.
static func top_for_field(plans: Array, pos: Vector3) -> Vector3:
	var c := G.cell_of(pos)
	for p in plans:
		if Vector2(p["field"]).distance_to(Vector2(c)) <= 8.0:
			return G.cell_center(p["hill"])
	return Vector3.INF


static func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Change #103: visual height in metres of one plateau at a world position (0 outside it).
## Steep cliff all round, except a straight slope down the ramp side. Visual only: no sim rule reads this.
static func plan_height(p: Dictionary, pos: Vector3) -> float:
	var centre := G.cell_center(p["hill"])
	var rel := Vector2(pos.x - centre.x, pos.z - centre.z) / G.CELL
	var d := rel.length()
	if d >= SLOPE_OUT:
		return 0.0
	var cliff := HEIGHT * (1.0 - smoothstep(RADIUS + 0.2, RING + 0.1, d))
	var h := _slope_along(rel, ramp_dir(p), cliff)
	for bd in p.get("breach_dirs", []):   # levelled ridge sections (change #23) slope down like the ramp
		h = maxf(h, _slope_along(rel, bd, cliff))
	return h


static func _slope_along(rel: Vector2, dir: Vector2, cliff: float) -> float:
	var along := rel.dot(dir)
	if along <= 0.0:
		return cliff
	var slope := HEIGHT * clampf((SLOPE_OUT - along) / (SLOPE_OUT - SLOPE_IN), 0.0, 1.0)
	return lerpf(slope, cliff, smoothstep(RAMP_REACH, RAMP_REACH + 0.5, absf(rel.cross(dir))))


## Highest plateau surface at a world position.
static func height_at(plans: Array, pos: Vector3) -> float:
	var h := 0.0
	for p in plans:
		h = maxf(h, plan_height(p, pos))
	return h


## Unit vector (cell space) from the plateau centre to the middle of its ramp cells. Works for mirrored plans too.
static func ramp_dir(p: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for c in p["ramp"]:
		sum += Vector2(c - p["hill"])
	return sum.normalized()


## One mesh per plateau, laid over the flat ground plane. Colour shows the surface: grass top, rock cliff, dirt ramp.
static func build_mesh(p: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := G.cell_center(p["hill"])
	var step := G.CELL / SUB
	var n := int(ceil(SLOPE_OUT)) * SUB
	for ix in range(-n, n):
		for iz in range(-n, n):
			var q: Array = []
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var v := centre + Vector3((ix + o.x) * step, 0.0, (iz + o.y) * step)
				v.y = plan_height(p, v)
				q.append(v)
			if maxf(maxf(q[0].y, q[1].y), maxf(q[2].y, q[3].y)) <= 0.001:
				continue  # flat: the ground plane already draws it
			for k in [0, 1, 2, 0, 2, 3]:  # clockwise from above = front face
				st.set_color(_surface_colour(p, q[k]))
				st.add_vertex(q[k])
	st.generate_normals()
	return st.commit()


static func _surface_colour(p: Dictionary, v: Vector3) -> Color:
	var e := 0.25
	var gx := plan_height(p, v + Vector3(e, 0, 0)) - plan_height(p, v - Vector3(e, 0, 0))
	var gz := plan_height(p, v + Vector3(0, 0, e)) - plan_height(p, v - Vector3(0, 0, e))
	var steep := Vector2(gx, gz).length() / (2.0 * e)  # rise per metre
	var new_look: bool = Models.art_look() == "new"   # #155 step 3: palette colours (scripts/art_palette.gd)
	var grass := Color(0.42, 0.45, 0.24).lerp(Color(0.55, 0.52, 0.31), v.y / HEIGHT)
	if new_look:
		grass = AP.SAND_DARK.lerp(AP.SAND, v.y / HEIGHT)
	# Blend by steepness (no hard thresholds: those drew zigzag bands across the triangles).
	# #172: the plateau top is a lighter, warmer tone than the ground, with a pale rim just inside the cliff edge.
	var centre := G.cell_center(p["hill"])
	var dcell := Vector2(v.x - centre.x, v.z - centre.z).length() / G.CELL
	var top := smoothstep(0.5 * HEIGHT, HEIGHT, v.y)
	grass = grass.lerp(TOP_TINT, 0.9 * top)
	var rim := smoothstep(RADIUS - 1.0, RADIUS - 0.2, dcell) * (1.0 - smoothstep(RADIUS + 0.1, RADIUS + 0.6, dcell)) * top
	grass = grass.lerp(RIM_TINT, 0.7 * rim)
	var col := grass.lerp(RAMP_TINT, smoothstep(0.1, 0.45, steep))  # amber ramp: where units can climb
	col = col.lerp(AP.ROCK_DARK if new_look else Color(0.33, 0.28, 0.24), smoothstep(0.65, 1.1, steep))  # rock face
	# Cheap, repeatable speckle from the position (no RNG: the game RNG must not move).
	var speck := fposmod(sin(v.x * 12.9898 + v.z * 78.233) * 43758.5453, 1.0)
	return col * (0.9 + 0.2 * speck)


## Change #103 step 1: draw the plateaus as raised ground instead of the flat disc of draw().
static func draw_relief(parent: Node3D, plans: Array) -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	for p in plans:
		var mi := MeshInstance3D.new()
		mi.mesh = build_mesh(p)
		mi.set_meta("plan", p)
		mi.material_override = m
		mi.add_to_group("relief")
		parent.add_child(mi)
		if Models.art_look() == "new":
			add_cliff_props(parent, p)


## Change #23: redraw one plateau after its ridge was levelled.
static func refresh_relief(p: Dictionary) -> void:
	if G.world == null:
		return
	for mi in G.world.get_tree().get_nodes_in_group("relief"):
		if mi.has_meta("plan") and mi.get_meta("plan") == p:
			mi.mesh = build_mesh(p)
	for h in G.world.get_tree().get_nodes_in_group("relief_props"):
		if h.has_meta("plan") and h.get_meta("plan") == p:
			var par: Node = h.get_parent()
			h.queue_free()
			add_cliff_props(par, p)


## #155 step 3 (art look "new" only): Canopus III cliff pieces stand on the plateau edge, skipping the ramp and any
## levelled section. Display only: no collision, heights and cells come from the plan as before.
static func add_cliff_props(parent: Node3D, p: Dictionary) -> void:
	var centre := G.cell_center(p["hill"])
	var open: Array = [ramp_dir(p)]
	open.append_array(p.get("breach_dirs", []))
	var holder := Node3D.new()
	holder.add_to_group("relief_props")
	holder.set_meta("plan", p)
	parent.add_child(holder)
	var n := int(TAU / CLIFF_STEP)
	for i in n:
		var a := i * TAU / n
		var d := Vector2(cos(a), sin(a))
		var skip := false
		for o in open:
			if d.dot(o) > 0.62:   # within about 52 degrees of a way up
				skip = true
		if skip:
			continue
		var pos := centre + Vector3(d.x, 0.0, d.y) * CLIFF_R
		pos.y = HEIGHT * 0.0
		# face outward: the piece's -Z side looks away from the plateau
		var piece = Models.model(holder, "canopus/models/%s.FBX" % CLIFFS[i % CLIFFS.size()], CLIFF_H, pos, atan2(d.x, d.y) + PI, null, true)
		if piece != null:
			Models.paint_all(piece, _cliff_mat())


static var _cliff_material: StandardMaterial3D

static func _cliff_mat() -> StandardMaterial3D:
	if _cliff_material == null:
		_cliff_material = Models._env_mat().duplicate()
		_cliff_material.albedo_color = CLIFF_TINT
	return _cliff_material
