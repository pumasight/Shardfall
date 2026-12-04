extends RefCounted
# Shardfall - GPL-3.0-or-later
## Job change #118: formation slots. A group move gives each unit its OWN spot on rings around the click,
## so units arrive spread out instead of all heading for one point. Static helpers, no state.

const GAP := 0.9       # free space between two slots on top of the two radii
const MAX_RINGS := 14


## Returns one destination per unit (same order as `units`) around `p`.
## Slots are open ground cells, not near a unit outside the group; assigned nearest-pair-first so paths do not cross.
static func assign(g, units: Array, p: Vector3) -> Array:
	var n := units.size()
	var spacing := GAP
	for u in units:
		spacing = maxf(spacing, u.radius * 2.0 + GAP)
	var slots := _free_slots(g, units, p, spacing, n)
	var dests: Array = []
	dests.resize(n)
	# Greedy: closest (unit, slot) pair first. n is small (a selection), so n*n pairs is fine.
	var pairs: Array = []
	for i in n:
		for j in slots.size():
			pairs.append([units[i].position.distance_squared_to(slots[j]), i, j])
	pairs.sort_custom(func(a, b): return a[0] < b[0])
	var used_u := {}
	var used_s := {}
	for pr in pairs:
		if used_u.has(pr[1]) or used_s.has(pr[2]):
			continue
		used_u[pr[1]] = true
		used_s[pr[2]] = true
		dests[pr[1]] = slots[pr[2]]
	for i in n:
		if dests[i] == null:   # ran out of free slots: nearest open cell to the click
			dests[i] = g.cell_center(g.nearest_open(g.cell_of(p)))
	return dests


static func _free_slots(g, units: Array, p: Vector3, spacing: float, want: int) -> Array:
	var out: Array = []
	var cand: Array = [p]
	for k in range(1, MAX_RINGS + 1):
		var r := spacing * k
		var cnt := maxi(6, int(TAU * r / spacing))
		for i in cnt:
			var a := TAU * i / cnt + k * 0.5   # rings are rotated so slots do not line up in spokes
			cand.append(p + Vector3(cos(a), 0.0, sin(a)) * r)
		if cand.size() >= want * 3 + 6:
			break
	for c in cand:
		if out.size() >= want:
			break
		if not g.is_open(g.cell_of(c)):
			continue
		if _taken(g, units, c, spacing * 0.5):
			continue
		out.append(c)
	return out


## True when a ground unit that is NOT part of the moving group already stands within `d` of the point.
static func _taken(g, units: Array, c: Vector3, d: float) -> bool:
	for o in g.units_near(c, d + 1.5):
		if o.flying or units.has(o):
			continue
		if o.position.distance_to(c) < d + o.radius:
			return true
	return false
