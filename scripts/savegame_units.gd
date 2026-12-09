# Shardfall - GPL-3.0-or-later
## Job change #96 (session 225): unit internal state for save/load. Saved per live unit: order, goal, path,
## target, harvest state, timers, patrol, waypoints, hold/retreat flags and so on. Object references are
## stored by identity that survives a reload: a unit by its index in the live-unit list, a building by its
## anchor cell and kind, a crystal by its position. Restored after the world and systems are rebuilt.
## Fields not listed here (static stats, nodes, squads) are not saved; squads are restored in savegame.gd.

extends RefCounted

const FIELDS := [
	"order", "goal", "guard", "posting", "returning", "post_away_t", "chasing", "path", "path_i", "target", "riding", "ferry_goal",
	"repath_t", "think_t", "stuck_t", "stuck_n", "near_t", "last_rot", "blocked_t", "lure_unseen", "back_t", "last_pos", "moving",
	"cooldown", "aim_t", "sick_until", "hstate", "htimer", "crystal", "refinery",
	"hwatch_state", "hwatch_d", "hwatch_t", "hwatch_pi", "hold_ground", "phantom_stop", "garrison",
	"retreating", "last_order_t", "react_resume", "react_anchor", "react_t", "hurt_t", "threat", "cover_t",
	"cover_moves", "cover_resume", "guard_of", "auto_guard", "hill_post", "guard_pt", "guard_bearing", "guard_moving", "scout_wait", "scout_msg_t",
	"flying", "scout_fled", "patrol", "patrol_loop", "patrol_i", "patrol_dir", "waypoints", "plan", "plan_i", "plan_phase", "plan_t", "plan_tries",
	"auto_fixing", "auto_fix_home", "auto_fix_t",
]


static func _live_units() -> Array:
	var out := []
	for u in G.units:
		if is_instance_valid(u) and u.alive:
			out.append(u)
	return out


static func _live_buildings() -> Array:
	var out := []
	for b in G.buildings:
		if is_instance_valid(b) and b.alive:
			out.append(b)
	return out


## Encode one value. Floats go through SavegameNum-style INF handling; objects become tagged references.
static func _enc(v, live_u: Array, live_b: Array):
	match typeof(v):
		TYPE_NIL:
			return null
		TYPE_VECTOR3:
			return {"v": [v.x, v.y, v.z]}
		TYPE_FLOAT:
			return {"f": (1.0e18 if is_inf(v) else v)}
		TYPE_INT, TYPE_BOOL, TYPE_STRING:
			return v
		TYPE_ARRAY, TYPE_PACKED_VECTOR3_ARRAY:   # the unit path is a PackedVector3Array; without this it was saved as null (session 227)
			var a := []
			for x in v:
				a.append(_enc(x, live_u, live_b))
			return {"a": a}
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[str(k)] = _enc(v[k], live_u, live_b)
			return {"d": d}
		TYPE_OBJECT:
			if not is_instance_valid(v):
				return null
			if v is Node and v in G.units:
				return {"u": live_u.find(v)}
			if v in G.buildings:
				return {"b": [v.cell0.x, v.cell0.y, str(v.kind)]}
			if v in G.crystals:
				return {"c": [v.position.x, v.position.z]}
			return null
	return null


static func _dec(e, cur, u_list: Array, live_b: Array):
	if e == null:
		return null
	if e is Dictionary:
		if e.has("v"):
			return Vector3(float(e["v"][0]), float(e["v"][1]), float(e["v"][2]))
		if e.has("f"):
			return 1.0e18 if float(e["f"]) >= 1.0e18 else float(e["f"])
		if e.has("a"):
			var a := []
			for x in e["a"]:
				a.append(_dec(x, null, u_list, live_b))
			return a
		if e.has("d"):
			var d := {}
			for k in e["d"]:
				d[k] = _dec(e["d"][k], null, u_list, live_b)
			return d
		if e.has("u"):
			var i := int(e["u"])
			return u_list[i] if i >= 0 and i < u_list.size() else null
		if e.has("b"):
			var cell := Vector2i(int(e["b"][0]), int(e["b"][1]))
			for b in live_b:
				if b.cell0 == cell and str(b.kind) == str(e["b"][2]):
					return b
			return null
		if e.has("c"):
			var p := Vector2(float(e["c"][0]), float(e["c"][1]))
			for c in G.crystals:
				if is_instance_valid(c) and Vector2(c.position.x, c.position.z).distance_to(p) < 0.01:
					return c
			return null
		return null
	# Plain numbers come back from JSON as floats; keep the type the unit field already has.
	if cur is int:
		return int(e)
	return e


static func out() -> Array:
	var lu := _live_units()
	var lb := _live_buildings()
	var res := []
	for u in lu:
		var d := {}
		for f in FIELDS:
			d[f] = _enc(u.get(f), lu, lb)
		res.append(d)
	return res


## `arr` comes from out(); the units must already be spawned in the same order.
static func restore(arr: Array) -> void:
	var lu := _live_units()
	var lb := _live_buildings()
	for i in mini(arr.size(), lu.size()):
		var u = lu[i]
		for f in FIELDS:
			var cur = u.get(f)
			var val = _dec(arr[i][f], cur, lu, lb)
			if cur is PackedVector3Array and val is Array:   # typed field: rebuild the packed array
				var pa := PackedVector3Array()
				for x in val:
					pa.append(x)
				val = pa
			u.set(f, val)
