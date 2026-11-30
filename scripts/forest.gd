# Shardfall - GPL-3.0-or-later
# Forest map generator (change #47): dense trees block ground units, dirt roads wind through them.
# Pure logic on cell coordinates, no scene nodes, so the test can run it alone. Point-symmetric like the
# normal map (cell c <-> N-1-c) so both sides are fair.
extends RefCounted

const MIN_RATIO := 1.5      # shortest base-to-base route must be this many times the straight line
const GEN_RATIO := 1.6      # generator aims higher than MIN_RATIO: buildings eat some cells near the bases
const MAX_TRIES := 40       # new road layouts to try until the ratio is met
const BEND_RAD := 0.85      # how hard a road swings off its heading before it swings back
const RUN_MIN := 4          # a road holds one heading this many cells at least ...
const RUN_MAX := 7          # ... and at most this many, so no long straight stretch exists
const WAYPOINTS := 10       # spine waypoints, alternately left and right of the straight line
const SWAY_MIN := 14.0       # how far (cells) a waypoint sits off the straight line, min ...
const SWAY_MAX := 18.0      # ... and max
const FORKS := 4            # dead-end side roads
const LOOPS := 0            # side roads that rejoin the network (they make shortcuts; off for now)


## clear: Array of Vector3i(cell x, cell y, radius in cells) kept free of trees (bases, crystal fields).
## roots: Array of Vector2i the roads must reach (crystal field centres). Returns
## {"open": PackedByteArray N*N (1 = road/clearing), "ratio": float, "tries": int, "base_a": Vector2i, "base_b": Vector2i}
static func generate(seed_value: int, base_a: Vector2i, base_b: Vector2i, clear: Array, roots: Array) -> Dictionary:
	var best := {}
	for attempt in MAX_TRIES:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + attempt * 7919
		var open := _layout(rng, base_a, clear, roots)
		var ratio := _route_ratio(open, base_a, base_b)
		if best.is_empty() or ratio > best["ratio"]:
			best = {"open": open, "ratio": ratio, "tries": attempt + 1, "base_a": base_a, "base_b": base_b}
		if ratio >= GEN_RATIO:
			break
	return best


static func _layout(rng: RandomNumberGenerator, base_a: Vector2i, clear: Array, roots: Array) -> PackedByteArray:
	var open := PackedByteArray()
	open.resize(G.N * G.N)
	var roads: Array[Vector2i] = []
	for z in clear:
		_disc(open, Vector2i(z.x, z.y), z.z)
		_disc(open, _mirror(Vector2i(z.x, z.y)), z.z)
	# Main spine: a serpentine from base A to base B. Waypoints sit alternately left and right of the straight
	# line; waypoint k and WAYPOINTS-1-k mirror each other, so the whole map stays point-symmetric.
	var chain: Array[Vector2i] = []
	var end_b := _mirror(base_a)
	var axis := Vector2(end_b - base_a)
	var perp := Vector2(-axis.y, axis.x).normalized()
	var mags: Array[float] = []
	for k in WAYPOINTS / 2:
		mags.append(rng.randf_range(SWAY_MIN, SWAY_MAX))
	for k in WAYPOINTS:
		var t := (float(k) + rng.randf_range(-0.15, 0.15)) / float(WAYPOINTS - 1) if k > 0 and k < WAYPOINTS - 1 else float(k) / float(WAYPOINTS - 1)
		var mag: float = mags[k] if k < WAYPOINTS / 2 else mags[WAYPOINTS - 1 - k]
		var sway := mag * (1.0 if k % 2 == 0 else -1.0)
		if k == 0 or k == WAYPOINTS - 1:
			sway = 0.0
		var p := Vector2(base_a) + axis * t + perp * sway
		chain.append(Vector2i(p.round()).clamp(Vector2i(4, 4), Vector2i(G.N - 5, G.N - 5)))
	for i in chain.size() - 1:
		_walk(rng, open, roads, chain[i], chain[i + 1])
	for r in roots:
		_walk(rng, open, roads, r, _nearest(roads, r))
		_walk(rng, open, roads, _mirror(r), _nearest(roads, _mirror(r)))
	for i in FORKS:
		var from: Vector2i = roads[rng.randi() % roads.size()]
		var to := from + Vector2i(rng.randi_range(-10, 10), rng.randi_range(-10, 10))
		_walk(rng, open, roads, from, to)
	for i in LOOPS:
		var a: Vector2i = roads[rng.randi() % roads.size()]
		var b: Vector2i = roads[rng.randi() % roads.size()]
		if a.distance_to(b) > 25.0:
			_walk(rng, open, roads, a, b)
	return open


# Winding road from a to b (and its mirror image): hold a heading off the straight line for a few cells,
# then swing to the other side. The last few cells go straight so the road meets its target.
static func _walk(rng: RandomNumberGenerator, open: PackedByteArray, roads: Array[Vector2i], a: Vector2i, b: Vector2i) -> void:
	var pos := Vector2(a)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var left := rng.randi_range(RUN_MIN, RUN_MAX)
	for step in 500:
		var to := Vector2(b) - pos
		if to.length() < 1.5:
			break
		var bend := 0.0 if to.length() < 6.0 else side * rng.randf_range(0.6, 1.0) * BEND_RAD
		pos += to.normalized().rotated(bend)
		pos = pos.clamp(Vector2(2, 2), Vector2(G.N - 3, G.N - 3))
		var c := Vector2i(pos.round())
		_carve(open, c)
		_carve(open, _mirror(c))
		roads.append(c)
		left -= 1
		if left <= 0:
			side = -side
			left = rng.randi_range(RUN_MIN, RUN_MAX)


static func _mirror(c: Vector2i) -> Vector2i:
	return Vector2i(G.N - 1 - c.x, G.N - 1 - c.y)


static func _nearest(cells: Array[Vector2i], p: Vector2i) -> Vector2i:
	var best := p
	var bd := 1.0e9
	for c in cells:
		var d := p.distance_squared_to(c)
		if d > 0 and d < bd:
			bd = d
			best = c
	return best


# Roads are 3 cells wide (6 m): room for a tank plus a trooper.
static func _carve(open: PackedByteArray, c: Vector2i) -> void:
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var x: int = c.x + dx
			var y: int = c.y + dy
			if x >= 1 and y >= 1 and x < G.N - 1 and y < G.N - 1:
				open[y * G.N + x] = 1


static func _disc(open: PackedByteArray, c: Vector2i, r: int) -> void:
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r:
				var x := c.x + dx
				var y := c.y + dy
				if x >= 1 and y >= 1 and x < G.N - 1 and y < G.N - 1:
					open[y * G.N + x] = 1


## Shortest walkable route length / straight line, both in cells. 0 when not connected.
static func _route_ratio(open: PackedByteArray, a: Vector2i, b: Vector2i) -> float:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, G.N, G.N)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in G.N:
		for x in G.N:
			if open[y * G.N + x] == 0:
				grid.set_point_solid(Vector2i(x, y), true)
	return path_ratio(grid.get_id_path(a, b), a, b)


static func path_ratio(path: Array, a: Vector2i, b: Vector2i) -> float:
	if path.size() < 2:
		return 0.0
	var total := 0.0
	for i in path.size() - 1:
		total += Vector2(path[i]).distance_to(Vector2(path[i + 1]))
	return total / maxf(Vector2(a).distance_to(Vector2(b)), 1.0)


## Longest run of path steps in one direction (a "straight road segment"), in cells.
static func longest_straight(path: Array) -> int:
	var best := 0
	var run := 0
	var last := Vector2i.ZERO
	for i in path.size() - 1:
		var d: Vector2i = path[i + 1] - path[i]
		run = run + 1 if d == last else 1
		last = d
		best = maxi(best, run)
	return best


## Change #47 step 2: a cell is "in forest" when a solid tree cell lies within 2 cells of it.
static func cover(open: PackedByteArray, n: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(n * n)
	for y in n:
		for x in n:
			var hit := 0
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var cx: int = x + dx
					var cy: int = y + dy
					if cx >= 0 and cy >= 0 and cx < n and cy < n and open[cy * n + cx] == 0:
						hit = 1
			out[y * n + x] = hit
	return out


## Change #47b: tree canopy over the old forest roads. About two-thirds of the road cells get canopy, in
## connected blobs (a smooth field, not random dots). The road between the two bases is kept clear, so there
## is always an open stretch where aerial scouts still see. Pure logic, like the rest of this file.
static func canopy(open: PackedByteArray, n: int, a: Vector2i, b: Vector2i) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(n * n)
	# Lab only (SHARDFALL_AIVAI_MIRROR_CANOPY=1): roll on f(c) + f(mirror c) so the canopy is point-symmetric.
	# Default off: normal play keeps the plain field.
	var mirror := OS.get_environment("SHARDFALL_AIVAI_MIRROR_CANOPY") == "1"
	var vals: Array = []
	for y in n:
		for x in n:
			if open[y * n + x] == 1:
				vals.append(_canopy_roll(x, y, n, mirror))
	vals.sort()
	if vals.is_empty():
		return out
	var thr: float = vals[int(vals.size() / 3.0)]  # bottom third stays open, so two-thirds are canopy
	for y in n:
		for x in n:
			if open[y * n + x] == 1 and _canopy_roll(x, y, n, mirror) >= thr:
				out[y * n + x] = 1
	for c in _road_path(open, n, a, b):
		out[c.y * n + c.x] = 0
	return out


static func _canopy_field(x: int, y: int) -> float:
	return sin(x * 0.13 + 1.3 * sin(y * 0.05)) + sin(y * 0.11 + 0.7 * cos(x * 0.07))


## The value that decides canopy for cell (x, y). With the lab flag it adds the point-mirror cell too.
static func _canopy_roll(x: int, y: int, n: int, mirror: bool) -> float:
	var v := _canopy_field(x, y)
	if mirror:
		v += _canopy_field(n - 1 - x, n - 1 - y)
	return v


## Breadth-first route over open road cells from a to b (empty if none).
static func _road_path(open: PackedByteArray, n: int, a: Vector2i, b: Vector2i) -> Array:
	var prev := {a: a}
	var q: Array = [a]
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		if c == b:
			break
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var nb: Vector2i = c + d
			if nb.x < 0 or nb.y < 0 or nb.x >= n or nb.y >= n or prev.has(nb) or open[nb.y * n + nb.x] != 1:
				continue
			prev[nb] = c
			q.append(nb)
	var path: Array = []
	if not prev.has(b):
		return path
	var cur: Vector2i = b
	while cur != a:
		path.append(cur)
		cur = prev[cur]
	path.append(a)
	return path


## Lab-only symmetry check (AI-vs-AI, session 84): how many road cells have a road at the mirror cell.
## Prints one line; used to tell whether the team-B edge comes from the road layout.
static func symmetry_line(open: PackedByteArray, n: int, a: Vector2i, b: Vector2i) -> String:
	var roads := 0
	var agree := 0
	for y in n:
		for x in n:
			if open[y * n + x] == 1:
				roads += 1
				var m := Vector2i(n - 1 - x, n - 1 - y)
				if open[m.y * n + m.x] == 1:
					agree += 1
	return "[forest-sym] roads=%d mirror_agree=%d (%.1f%%) route_ratio=%.3f" % [roads, agree, 100.0 * agree / max(roads, 1), _route_ratio(open, a, b)]
