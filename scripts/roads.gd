# Shardfall - GPL-3.0-or-later
extends RefCounted
## Road planner (change #49 step 1). Pure grid search, no scene or G needed, so it is easy to test.
## A road runs 4-way from cell a to cell b, follows the terrain (the caller's cost function) and is never
## straight for long: a run in one direction is cut off after MAX_RUN cells, which forces a bend.

const MAX_RUN := 12        # longest straight stretch in cells
const TURN_COST := 0.3     # a small price per bend, so roads do not zig-zag for nothing
const BRIDGE_EXTRA := 8.0  # extra cost of a water cell when bridges are allowed
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

## cost: Callable(Vector2i) -> float. < 0 = blocked (cliff, mountain, building); >= 1 = price to build a cell.
## water: Callable(Vector2i) -> bool, true for river cells (only crossable when allow_bridge).
## Returns {"ok": bool, "path": Array[Vector2i], "bridges": Array[Vector2i], "cost": float, "reason": String}.
static func plan(n: int, a: Vector2i, b: Vector2i, cost: Callable, water: Callable = Callable(), allow_bridge := false) -> Dictionary:
	var fail := {"ok": false, "path": [], "bridges": [], "cost": 0.0, "reason": "no route"}
	if a == b or not _in(n, a) or not _in(n, b):
		return fail
	# State = (cell, heading, run length). The queue is a simple binary heap in a dictionary-free array.
	var best := {}
	var came := {}
	var heap: Array = []   # [f, g, key]
	var start_key := _key(a, -1, 0)
	best[start_key] = 0.0
	_push(heap, [_h(a, b), 0.0, start_key, a, -1, 0])
	var goal_key := -1
	while not heap.is_empty():
		var cur: Array = _pop(heap)
		var g: float = cur[1]
		var key: int = cur[2]
		if g > best.get(key, INF):
			continue
		var c: Vector2i = cur[3]
		if c == b:
			goal_key = key
			break
		for d in 4:
			var run: int = (cur[5] + 1) if d == cur[4] else 1
			if run > MAX_RUN:
				continue
			var nc: Vector2i = c + DIRS[d]
			if not _in(n, nc):
				continue
			var step: float = cost.call(nc)
			var is_water: bool = water.is_valid() and water.call(nc)
			if is_water:
				if not allow_bridge:
					continue
				step = 1.0 + BRIDGE_EXTRA
			elif step < 0.0:
				continue
			if cur[4] != -1 and d != cur[4]:
				step += TURN_COST
			var nk := _key(nc, d, run)
			var ng := g + step
			if ng < best.get(nk, INF):
				best[nk] = ng
				came[nk] = key
				_push(heap, [ng + _h(nc, b), ng, nk, nc, d, run])
	if goal_key < 0:
		return fail
	var path: Array = []
	var k := goal_key
	while true:
		path.push_front(_cell_of_key(n, k))
		if not came.has(k):
			break
		k = came[k]
	var bridges: Array = []
	for c in path:
		if water.is_valid() and water.call(c):
			bridges.append(c)
	return {"ok": true, "path": path, "bridges": bridges, "cost": best[goal_key], "reason": ""}


## Longest run of steps in one direction.
static func longest_straight(path: Array) -> int:
	var best_run := 0
	var run := 0
	var last := Vector2i.ZERO
	for i in path.size() - 1:
		var d: Vector2i = path[i + 1] - path[i]
		run = run + 1 if d == last else 1
		last = d
		best_run = maxi(best_run, run)
	return best_run


static func _in(n: int, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < n and c.y < n


static func _h(c: Vector2i, b: Vector2i) -> float:
	return float(absi(c.x - b.x) + absi(c.y - b.y))


# key packs cell (x, y < 256), heading (-1..3 -> 0..4) and run (0..MAX_RUN) into one int.
static func _key(c: Vector2i, d: int, run: int) -> int:
	return ((c.x * 256 + c.y) * 5 + (d + 1)) * 32 + run


static func _cell_of_key(_n: int, k: int) -> Vector2i:
	var cc: int = k / (32 * 5)
	return Vector2i(cc / 256, cc % 256)


static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if heap[p][0] <= heap[i][0]:
			break
		var t = heap[p]
		heap[p] = heap[i]
		heap[i] = t
		i = p


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i := 0
		var sz := heap.size()
		while true:
			var l := i * 2 + 1
			var r := l + 1
			var m := i
			if l < sz and heap[l][0] < heap[m][0]:
				m = l
			if r < sz and heap[r][0] < heap[m][0]:
				m = r
			if m == i:
				break
			var t = heap[m]
			heap[m] = heap[i]
			heap[i] = t
			i = m
	return top
