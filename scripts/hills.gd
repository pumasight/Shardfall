# Shardfall - GPL-3.0-or-later
extends RefCounted
## Change #57 step 1: one high-ground plateau per harvest area.
## A plateau is a disc of level-2 cells, ringed by solid cliff cells, with ONE ramp gap (level-1 cells)
## on the side facing its field. It overlooks the field but does not wall it off.
## Opt-in with SHARDFALL_HILLS=1 for now; the AI and the rules come in later steps.
## Every step checks that both bases still reach every field, and that the plateau has exactly one way in.

const RADIUS := 4          # plateau radius in cells (8 m)
const RING := 5            # outer edge of the cliff ring in cells (10 m)
const OFFSET := 10.0       # plateau centre distance from its field, in cells (20 m)
const RAMP_MID := 4.5      # the ramp sits on the ring, this far from the plateau centre
const RAMP_REACH := 1.2    # ramp cells lie within this many cells of the ramp point
const BASE_CLEAR := 6.0    # keep plateaus at least this many cells from a base
const TOP_LEVEL := 2
const RAMP_LEVEL := 1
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
	var q := {"field": field, "hill": _mir(p["hill"])}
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
	return {"field": field, "hill": hill, "top": top, "ramp": ramp, "ring": ring}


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
