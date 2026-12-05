# Shardfall - GPL-3.0-or-later
## Job change #150: the river's nature scenery on the Forest + river map. DISPLAY ONLY: it reads G.water / G.tree_cells and
## never changes the path grid, G.water, the seeded RNG, saves or replays. (Forest.generate and _make_river decide the cells.)
## - a rocky corner mountain (heightfield mesh) at the river's upstream end, the river springs out of a cleft in it,
## - the tall fall comes down its side (the fall itself is drawn by water.gd), a gorge and plunge pool below it,
## - one lake ON the river (stream enters one end, leaves the other) with a sand shore, reeds, rocks,
## - one small pond fed by a little tributary stream, stones in the shallows.
## All positions come from fixed formulas / a hash of the cell (no RNG), so every run looks the same.
extends RefCounted

const Models = preload("res://scripts/models.gd")
const Water = preload("res://scripts/water.gd")

const PEAK := 15.0         # mountain height in metres
const RA := 30.0           # mountain reach along the river diagonal, in cells
const RB := 26.0           # and across it
const LAKE_A := 10.0       # lake half length along the river (cells), half width below
const LAKE_B := 6.0
const SAND := 1.25         # shore sand: multiple of the lake size
const MARGIN := 14         # the mountain mesh reaches this many cells beyond the map edge (it just stands on the desert floor)

static var _hv := {}       # vertex height grid: Vector2i(vx, vy) -> metres (cell-corner coordinates)


static func _hash(a: int, b: int) -> float:
	var v: int = absi((a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995)
	v = absi((v ^ (v >> 13)) * 1274126177)
	return float(v & 0xffff) / 65535.0


static func _solid_cell(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= G.N or c.y >= G.N:
		return true
	return G.tree_cells.has(c) or G.water.has(c)


static func _is_hole(c: Vector2i, n: int) -> bool:
	return G.water.has(c) and c.x + c.y >= n + Water.SPRING_T


static func _raw(vx: float, vy: float, n: int) -> float:
	var a := (vx + vy) * 0.7071
	var b := (vx - vy) * 0.7071
	var ex := (a - 4.0) / RA
	var ey := b / RB
	var d := sqrt(ex * ex + ey * ey)
	var fs := 1.0 - smoothstep(0.30, 1.0, d)
	var rough := (sin(vx * 0.55 + 1.3) * cos(vy * 0.47 + 0.4) + 0.6 * sin((vx + vy) * 0.9 + 2.0)) * 0.5
	var h := PEAK * fs * (1.0 + 0.30 * rough) + (_hash(int(vx), int(vy)) - 0.5) * 2.4 * fs
	h += 0.9 * sin(h * 2.2) * smoothstep(3.0, 10.0, h)   # rock strata: gentle terraces on the upper slopes
	# rocky shoulders beside the upstream channel, so the water sits in a cleft and the fall has a wall on each side
	var sf := float(n + Water.FALL_T)
	var sh := (Water.DROP + 0.3) * (1.0 - smoothstep(sf + 2.0, sf + 12.0, vx + vy)) * (1.0 - smoothstep(4.0, 12.0, absf(vx - vy)))
	return maxf(maxf(h, sh), 0.0)


## Height of the mountain surface at a world position (bilinear on the vertex grid; 0 outside).
static func height_at(wx: float, wz: float) -> float:
	var fx := wx / G.CELL
	var fy := wz / G.CELL
	var x0 := floori(fx)
	var y0 := floori(fy)
	var tx := fx - x0
	var ty := fy - y0
	var h00: float = _hv.get(Vector2i(x0, y0), 0.0)
	var h10: float = _hv.get(Vector2i(x0 + 1, y0), 0.0)
	var h01: float = _hv.get(Vector2i(x0, y0 + 1), 0.0)
	var h11: float = _hv.get(Vector2i(x0 + 1, y0 + 1), 0.0)
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), ty)


## The mountain: returns {"tris": int, "peak": float, "road_cells": int}.
static func mountain(root: Node3D, n: int, rock_idx_start: int = 0) -> Dictionary:
	_hv = {}
	var lo := -MARGIN
	var hi := 54
	var raw := {}
	for vy in range(lo, hi + 1):
		for vx in range(lo, hi + 1):
			raw[Vector2i(vx, vy)] = _raw(float(vx), float(vy), n)
	# one soft pass, then the road mask: a vertex touching any road (open forest) cell stays flat, so roads are never covered
	var road_cells := 0
	for vy in range(lo, hi + 1):
		for vx in range(lo, hi + 1):
			var v := Vector2i(vx, vy)
			var sum: float = raw[v]
			var cnt := 1.0
			for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if raw.has(v + dv):
					sum += raw[v + dv] * 0.5
					cnt += 0.5
			var h: float = 0.5 * raw[v] + 0.5 * (sum / cnt)
			for dc in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
				if not _solid_cell(v + dc):
					h = 0.0
					road_cells += 1
					break
			_hv[v] = h
	var w := hi - lo + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for vy in range(lo, hi + 1):
		for vx in range(lo, hi + 1):
			var v := Vector2i(vx, vy)
			var h: float = _hv[v]
			var hx1: float = _hv.get(v + Vector2i(1, 0), h)
			var hx0: float = _hv.get(v + Vector2i(-1, 0), h)
			var hy1: float = _hv.get(v + Vector2i(0, 1), h)
			var hy0: float = _hv.get(v + Vector2i(0, -1), h)
			var nr := Vector3(-(hx1 - hx0) / (2.0 * G.CELL), 1.0, -(hy1 - hy0) / (2.0 * G.CELL)).normalized()
			verts.append(Vector3(vx * G.CELL, h, vy * G.CELL))
			norms.append(nr)
			var t1 := smoothstep(1.0, 5.0, h)
			var t2 := smoothstep(7.0, 13.0, h)
			var c := Color(0.13, 0.19, 0.08).lerp(Color(0.24, 0.19, 0.13), t1).lerp(Color(0.34, 0.31, 0.27), t2)   # darker than it looks: the sun is strong
			c = c.lerp(Color(0.22, 0.20, 0.18), smoothstep(0.30, 0.65, 1.0 - nr.y))
			var jit := (_hash(vx + 5, vy + 9) - 0.5) * 0.12
			cols.append(Color(clampf(c.r + jit, 0, 1), clampf(c.g + jit, 0, 1), clampf(c.b + jit, 0, 1)))
	var tris := 0
	var skirt_v := PackedVector3Array()
	var skirt_n := PackedVector3Array()
	var skirt_c := PackedColorArray()
	var skirt_i := PackedInt32Array()
	for cy in range(lo, hi):
		for cx in range(lo, hi):
			var c := Vector2i(cx, cy)
			var i00 := (cy - lo) * w + (cx - lo)
			var hmax := maxf(maxf(verts[i00].y, verts[i00 + 1].y), maxf(verts[i00 + w].y, verts[i00 + w + 1].y))
			if _is_hole(c, n) or hmax < 0.04:
				continue
			# triangles split along the river diagonal so the cleft edges stay clean
			idx.append_array([i00, i00 + 1, i00 + w + 1, i00, i00 + w + 1, i00 + w])
			tris += 2
	# skirts: a rock wall wherever a mountain cell borders a river cell that is drawn as a hole (the ledge, the cleft head, the gorge)
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for hy in range(0, G.N):
		for hx in range(0, G.N):
			var hc := Vector2i(hx, hy)
			if not _is_hole(hc, n):
				continue
			var floor_y: float = (Water.DROP - 0.05) if hx + hy < n + Water.FALL_T else 0.0
			for d in dirs:
				var nb: Vector2i = hc + d
				if _is_hole(nb, n):
					continue
				# the shared edge's two corner vertices
				var p0: Vector2i
				var p1: Vector2i
				if d == Vector2i(1, 0):
					p0 = Vector2i(hx + 1, hy); p1 = Vector2i(hx + 1, hy + 1)
				elif d == Vector2i(-1, 0):
					p0 = Vector2i(hx, hy); p1 = Vector2i(hx, hy + 1)
				elif d == Vector2i(0, 1):
					p0 = Vector2i(hx, hy + 1); p1 = Vector2i(hx + 1, hy + 1)
				else:
					p0 = Vector2i(hx, hy); p1 = Vector2i(hx + 1, hy)
				var h0: float = _hv.get(p0, 0.0)
				var h1: float = _hv.get(p1, 0.0)
				if h0 <= floor_y + 0.02 and h1 <= floor_y + 0.02:
					continue
				var base := skirt_v.size()
				var nrm := (Vector3(-d.x, 0.0, -d.y) * 0.5 + Vector3.UP * 0.6).normalized()   # tilted up a little so the wall is not black in shadow
				for pp in [[p0, maxf(h0, floor_y)], [p1, maxf(h1, floor_y)], [p0, floor_y], [p1, floor_y]]:
					skirt_v.append(Vector3(pp[0].x * G.CELL, pp[1], pp[0].y * G.CELL))
					skirt_n.append(nrm)
				var top := Color(0.32, 0.29, 0.25)
				var bot := Color(0.20, 0.18, 0.16)
				skirt_c.append_array([top, top, bot, bot])
				skirt_i.append_array([base, base + 3, base + 1, base, base + 2, base + 3])
				tris += 2
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts + skirt_v
	arr[Mesh.ARRAY_NORMAL] = norms + skirt_n
	arr[Mesh.ARRAY_COLOR] = cols + skirt_c
	var all_i := idx.duplicate()
	for k in skirt_i:
		all_i.append(k + verts.size())
	arr[Mesh.ARRAY_INDEX] = all_i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	_trees_on_mountain()
	var rocks := _mountain_rocks(root, n)
	return {"tris": tris, "peak": PEAK, "road_cells": road_cells, "rocks": rocks}


## Trees on the lower slopes (standing on the surface), thinner higher up, none near the top. Visual only (cells stay solid).
static func _trees_on_mountain() -> void:
	if G.tree_mm == null:
		return
	for c in G.tree_idx.keys():
		if G.water.has(c):
			continue
		var p := G.cell_center(c)
		var h := height_at(p.x, p.z)
		if h < 0.3:
			continue
		var i: int = G.tree_idx[c]
		var keep := 1.0 - smoothstep(1.0, 9.5, h)
		if _hash(c.x * 3 + 1, c.y * 5 + 2) > keep:
			G.tree_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		var sc := (0.8 + 0.5 * float((c.x * 7 + c.y * 13) % 5) / 4.0) * (1.0 - 0.3 * h / 9.5)
		G.tree_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(p.x, h + 2.25 * sc - 0.3, p.z)))


static func _rock(root: Node3D, pos: Vector3, fit: float, k: int) -> void:
	var ri := k % 6
	var rn: String = ["rock_largeA", "rock_largeB", "rock_largeC", "rock_largeD", "rock_largeE", "rock_largeF"][ri]
	var node := Models.rock_model(root, "nature/%s.glb" % rn, fit, pos + Vector3(0, -0.15 * fit, 0), _hash(k, 77) * TAU, ri)
	if node != null:
		_darken(node)   # rocks blew out to white in the sun: keep their shape and texture, scale the colour down


static func _darken(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m = mi.get_active_material(i)
			if m is StandardMaterial3D:
				var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.albedo_color = d.albedo_color * Color(0.42, 0.40, 0.38)
				mi.set_surface_override_material(i, d)
	for c in n.get_children():
		_darken(c)


## Boulders: on the slopes, around the cleft head, the plunge pool, and a few stones in the shallows.
static func _mountain_rocks(root: Node3D, n: int) -> int:
	var count := 0
	var sf := float(n + Water.FALL_T)
	var sp := float(n + Water.SPRING_T)
	for k in 46:   # slopes
		var vx := 2.0 + _hash(k, 1) * 36.0
		var vy := 2.0 + _hash(k, 2) * 36.0
		var c := Vector2i(int(vx), int(vy))
		if G.water.has(c) or not _solid_cell(c):
			continue
		var h := height_at(vx * G.CELL, vy * G.CELL)
		if h < 1.5:
			continue
		_rock(root, Vector3(vx * G.CELL, h, vy * G.CELL), 2.5 + _hash(k, 3) * 4.5, k)
		count += 1
	for k in 12:   # the cleft head: big rocks framing the spring
		var s := sp + _hash(k, 4) * 5.0 - 3.0
		var u := (7.0 + _hash(k, 5) * 3.0) * (1.0 if k % 2 == 0 else -1.0)
		if k >= 8:
			u = (_hash(k, 6) - 0.5) * 6.0
			s = sp - 2.0 - _hash(k, 7) * 2.0
		var vx := (s + u) * 0.5
		var vy := (s - u) * 0.5
		var h := height_at(vx * G.CELL, vy * G.CELL)
		_rock(root, Vector3(vx * G.CELL, h, vy * G.CELL), 3.0 + _hash(k, 8) * 3.0, k + 100)
		count += 1
	for k in 14:   # gorge and plunge pool
		var s := sf + 1.0 + _hash(k, 9) * 9.0
		var u := (5.5 + _hash(k, 10) * 3.0) * (1.0 if k % 2 == 0 else -1.0)
		var vx := (s + u) * 0.5
		var vy := (s - u) * 0.5
		if G.water.has(Vector2i(int(vx), int(vy))) or not _solid_cell(Vector2i(int(vx), int(vy))):
			continue
		var h := height_at(vx * G.CELL, vy * G.CELL)
		_rock(root, Vector3(vx * G.CELL, h, vy * G.CELL), 1.8 + _hash(k, 11) * 2.4, k + 200)
		count += 1
	return count


## Build lake, pond, tributary and shallows. `forest_cell` = Callable(cell) -> bool "plain forest" (solid, not water, not a hill).
## Returns [{kind, cell, pos, r, ...}, ...] (lake first), each with "footprint": non-river cells it sits on.
static func build(root: Node3D, n: int, bases: Array, fields: Array, forest_cell: Callable) -> Array:
	var made: Array = []
	var animate := Water.mode() == "full"
	var lake := _lake(root, n, forest_cell, animate)
	if not lake.is_empty():
		made.append(lake)
	var pond := _pond(root, n, bases, fields, forest_cell, animate, lake)
	if not pond.is_empty():
		made.append(pond)
	_shallows(root, n)
	return made


static func _flow_at(n: int, t: float) -> Vector2:
	var d := Water.centre(t, Water.RIVER_BEND_DEFAULT)
	var dd := d * (-2.0 * t / (22.0 * 22.0))
	return Vector2((1.0 + dd) * 0.5, (1.0 - dd) * 0.5).normalized()


static func _ellipse_cells(c: Vector3, f: Vector2, a: float, b: float) -> Array:
	var out: Array = []
	var rc := int(ceil(maxf(a, b) / G.CELL)) + 1
	var cc := G.cell_of(c)
	for dy in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var q := cc + Vector2i(dx, dy)
			var p := G.cell_center(q) - c
			var al := p.x * f.x + p.z * f.y
			var ac := -p.x * f.y + p.z * f.x
			if (al / a) * (al / a) + (ac / b) * (ac / b) <= 1.0:
				out.append(q)
	return out


static func _hide_trees(cells: Array) -> void:
	if G.tree_mm == null:
		return
	for q in cells:
		if G.tree_idx.has(q):
			G.tree_mm.set_instance_transform(G.tree_idx[q], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


static func _lake(root: Node3D, n: int, forest_cell: Callable, animate: bool) -> Dictionary:
	var best := {}
	var best_score := 1e9
	for shrink: float in [1.0, 0.85, 0.7, 0.55]:
		var a := LAKE_A * G.CELL * shrink
		var b := LAKE_B * G.CELL * shrink
		for ti in range(-44, -13, 2):
			var t := float(ti)
			if t < float(Water.FALL_T) + 6.0 + 14.2 * shrink:   # leave a stretch of river between the plunge pool and the lake
				continue
			var d := Water.centre(t, Water.RIVER_BEND_DEFAULT)
			var s := t + float(n)
			var cx := (s + d) * 0.5
			var cy := (s - d) * 0.5
			var pos := Vector3(cx * G.CELL, 0.0, cy * G.CELL)
			var f := _flow_at(n, t)
			var foot := _ellipse_cells(pos, f, a * SAND, b * SAND)
			var ok := true
			for q in foot:
				if not G.water.has(q) and not forest_cell.call(q):
					ok = false
					break
			if ok:
				var score := absf(t + 30.0)
				if score < best_score:
					best_score = score
					best = {"t": t, "pos": pos, "f": f, "a": a, "b": b, "foot": foot}
		if not best.is_empty():
			break
	if best.is_empty():
		return {}
	var pos: Vector3 = best["pos"]
	var f: Vector2 = best["f"]
	var a: float = best["a"]
	var b: float = best["b"]
	var theta := atan2(-f.y, f.x)
	var rot := Basis(Vector3.UP, theta)
	_hide_trees(best["foot"])
	# sand shore, a wet darker ring, then the water (an ellipse stretched along the river)
	_disc(root, pos, rot, a * SAND, b * SAND, 0.03, Color(0.66, 0.58, 0.40))
	_disc(root, pos, rot, a * 1.1, b * 1.1, 0.045, Color(0.46, 0.40, 0.29))
	var plane := PlaneMesh.new()
	plane.size = Vector2(a * 2.0, b * 2.0)
	var mat := Water.make_mat(true, animate)
	mat.set_shader_parameter("flow_dir", f)
	if animate:
		mat.set_shader_parameter("speed", 0.55)
	plane.material = mat
	var wi := MeshInstance3D.new()
	wi.mesh = plane
	wi.transform = Transform3D(rot, pos + Vector3(0, 0.075, 0))
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wi)
	_reeds(root, pos, f, a * 1.12, b * 1.12, 44, 7)
	# rocks on the shore (fixed pattern)
	for k in 10:
		var ang := float(k) * 2.399 + 0.7
		var rp := pos + _ell_point(f, a * 1.18, b * 1.18, ang)
		if G.water.has(G.cell_of(rp)):
			continue
		_rock(root, rp, 1.2 + _hash(k, 31) * 1.6, 300 + k)
	return {"kind": "lake", "cell": G.cell_of(pos), "pos": pos, "r": a, "b": b, "f": f, "footprint": best["foot"]}


static func _ell_point(f: Vector2, a: float, b: float, ang: float) -> Vector3:
	var al := cos(ang) * a
	var ac := sin(ang) * b
	return Vector3(al * f.x - ac * f.y, 0.0, al * f.y + ac * f.x)


static func _disc(root: Node3D, pos: Vector3, rot: Basis, a: float, b: float, y: float, col: Color) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.04
	cyl.radial_segments = 40
	cyl.material = Models.mat(col, 0.0, 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.transform = Transform3D(rot * Basis.from_scale(Vector3(a, 1.0, b)), pos + Vector3(0, y, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _reeds(root: Node3D, pos: Vector3, f: Vector2, a: float, b: float, count: int, salt: int) -> void:
	var reed := CylinderMesh.new()
	reed.top_radius = 0.0
	reed.bottom_radius = 0.07
	reed.height = 1.1
	reed.material = Models.mat(Color(0.30, 0.42, 0.18), 0.0, 0.9)
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	rm.mesh = reed
	rm.instance_count = count
	for i in count:
		var ang := float(i) * 2.399 + float(salt)
		var grow := 1.0 + 0.08 * float(i % 4)
		var sc := 0.7 + 0.1 * float((i * 5) % 6)
		var p := pos + _ell_point(f, a * grow, b * grow, ang)
		if G.water.has(G.cell_of(p)):   # the stream enters and leaves here: no reeds across the river mouth
			p = Vector3(p.x, -5.0, p.z)
		rm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, sc, 1)), Vector3(p.x, 0.55 * sc, p.z) if p.y > -1.0 else p))
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = rm
	root.add_child(rmi)


## A small round pond beside the river, fed by a little tributary stream that joins the river.
static func _pond(root: Node3D, n: int, bases: Array, fields: Array, forest_cell: Callable, animate: bool, lake: Dictionary) -> Dictionary:
	var r := 3.2 * G.CELL
	var best := {}
	var best_score := 1e9
	for side: float in [1.0, -1.0]:
		for ti in range(-44, 45, 2):
			var t := float(ti)
			if t > -22.0 and t < 24.0:   # keep clear of the bridge / ferry / centre
				continue
			var d := Water.centre(t, Water.RIVER_BEND_DEFAULT)
			var s := t + float(n)
			var f := _flow_at(n, t)
			var perp := Vector2(-f.y, f.x) * side
			var cx := (s + d) * 0.5 * G.CELL
			var cy := (s - d) * 0.5 * G.CELL
			for dist: float in [16.0, 20.0, 24.0]:
				var pos := Vector3(cx + perp.x * dist * G.CELL, 0.0, cy + perp.y * dist * G.CELL)
				var pc := G.cell_of(pos)
				var near := false
				for bb in bases:
					if Vector2(pc).distance_to(Vector2(bb)) < 18.0:
						near = true
				for bb in fields:
					if Vector2(pc).distance_to(Vector2(bb)) < 14.0:
						near = true
				if near or pos.x < 12.0 or pos.z < 12.0 or pos.x > (G.N - 6) * G.CELL or pos.z > (G.N - 6) * G.CELL:
					continue
				if not lake.is_empty() and (lake["pos"] as Vector3).distance_to(pos) < 34.0:
					continue
				# pond footprint and the stream line must be plain forest until the river edge
				var foot := _ellipse_cells(pos, Vector2(1, 0), r * 1.3, r * 1.3)
				var ok := true
				for q in foot:
					if not forest_cell.call(q):
						ok = false
						break
				var line: Array = []
				if ok:
					var steps := int(dist * G.CELL / 1.4)
					for i in steps:
						var pp := pos - Vector3(perp.x, 0.0, perp.y) * (float(i) * 1.4)
						var q := G.cell_of(pp)
						if G.water.has(q):
							break
						if not forest_cell.call(q):
							ok = false
							break
						line.append(pp)
				if not ok or line.size() < 4:
					continue
				var score := dist + absf(t + 34.0) * 0.1
				if score < best_score:
					best_score = score
					best = {"pos": pos, "perp": perp, "foot": foot, "line": line}
	if best.is_empty():
		return {}
	var pos: Vector3 = best["pos"]
	var perp: Vector2 = best["perp"]
	_hide_trees(best["foot"])
	_disc(root, pos, Basis.IDENTITY, r * 1.3, r * 1.3, 0.03, Color(0.64, 0.57, 0.39))
	var plane := PlaneMesh.new()
	plane.size = Vector2(r * 2.0, r * 2.0)
	var mat := Water.make_mat(true, animate)
	mat.set_shader_parameter("flow_dir", -perp)
	if animate:
		mat.set_shader_parameter("speed", 0.5)
	plane.material = mat
	var wi := MeshInstance3D.new()
	wi.mesh = plane
	wi.position = pos + Vector3(0, 0.075, 0)
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wi)
	_reeds(root, pos, Vector2(1, 0), r * 1.1, r * 1.1, 22, 3)
	# the tributary: small quads along the line, flowing toward the river, with a gentle wiggle
	var line: Array = best["line"]
	var qm := PlaneMesh.new()
	qm.size = Vector2(1.7, 1.7)
	var smat := Water.make_mat(false, animate)
	qm.material = smat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = qm
	mm.instance_count = line.size()
	var fl := -perp
	var cut: Array = []
	for i in line.size():
		var wig := sin(float(i) * 0.45) * 0.5
		var p: Vector3 = line[i] + Vector3(-perp.y, 0.0, perp.x) * wig
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, 0.06, p.z)))
		mm.set_instance_custom_data(i, Color(fl.x, fl.y, 0.0, 0.0))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				cut.append(G.cell_of(p) + Vector2i(dx, dy))
	_hide_trees(cut)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return {"kind": "pond", "cell": G.cell_of(pos), "pos": pos, "r": r, "footprint": best["foot"], "stream": line.size()}


## Stones in the shallows along both banks of the river below the fall (small, fixed pattern).
static func _shallows(root: Node3D, n: int) -> void:
	var cells: Array = G.water.keys()
	cells.sort()
	var k := 0
	for c in cells:
		if c.x + c.y < n + Water.FALL_T + 8 or c.x + c.y > n + 30:
			continue
		if _hash(c.x, c.y) > 0.07:
			continue
		var edge := false
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not G.water.has(c + d):
				edge = true
		if not edge:
			continue
		var p := G.cell_center(c)
		_rock(root, Vector3(p.x, 0.05, p.z), 0.7 + _hash(c.x, c.y + 1) * 0.7, 400 + k)
		k += 1
