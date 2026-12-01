# Shardfall - GPL-3.0-or-later
# Forest "Unknowns" (change #50): hidden, territorial creatures in the forest map. Any ground unit of either side
# that stands inside a territory is warned (rustle + dark puffs), then killed, one unit per cooldown. They never
# leave their patch. A territory is unknown to a team until one of that team's units died there, or that team's
# sensor / (non-canopied) aerial scout sees its centre; then it shows as a faint red patch and the path planner
# avoids it. Mortar shells landing inside hurt it; it can be killed for good. Same rules for both teams.
# Path costs live in the shared A* grid, so once EITHER side knows a territory both route around it (a known leak,
# noted in JOURNAL). Placement and the rules are pure functions so the test can use them directly.
extends RefCounted

const COUNT_PAIRS := 2          # mirrored pairs, so 4 territories (spec: 3-5)
const R_MIN := 6                # territory radius in cells ...
const R_MAX := 8                # ... min and max
const WARN_TIME := 1.5          # seconds between the warning and the strike
const COOLDOWN := 8.0           # seconds between strikes
const HP := 150.0               # about 3 mortar shells (55 dmg each)
const AVOID_BASE := 11          # cells kept free around bases
const AVOID_FIELD := 7         # cells kept free around crystal fields
const PATH_WEIGHT := 6.0        # A* cost multiplier inside a known territory
const STEP := 0.25              # seconds between rule updates


## avoid: Array of Vector3i(cell x, cell y, radius). open: forest road map (1 = road/clearing).
## targets: cells that must stay reachable over road without touching any territory (bases first).
## Returns Array of {"c": Vector2i, "r": int}.
static func place(open: PackedByteArray, n: int, rng: RandomNumberGenerator, avoid: Array, water: Dictionary, targets: Array) -> Array:
	var out: Array = []
	for pair in COUNT_PAIRS:
		for attempt in 600:
			var r := rng.randi_range(R_MIN, R_MAX)
			var c := Vector2i(rng.randi_range(r + 3, n - r - 4), rng.randi_range(r + 3, n - r - 4))
			var m := Vector2i(n - 1 - c.x, n - 1 - c.y)
			if open[c.y * n + c.x] != 0 or c.distance_to(m) < 2.0 * r + 3.0:
				continue
			if not _fits(open, n, c, r, avoid, water, out) or not _fits(open, n, m, r, avoid, water, out):
				continue
			var trial := out.duplicate()
			trial.append({"c": c, "r": r})
			trial.append({"c": m, "r": r})
			if connected(open, n, trial, targets):
				out = trial
				break
	# Tight maps may refuse the second mirrored pair: fall back to single spots (the rules stay team-neutral).
	for attempt in 600:
		if out.size() >= 3:
			break
		var r := rng.randi_range(R_MIN, R_MAX)
		var c := Vector2i(rng.randi_range(r + 3, n - r - 4), rng.randi_range(r + 3, n - r - 4))
		if open[c.y * n + c.x] == 0 and _fits(open, n, c, r, avoid, water, out):
			var trial := out.duplicate()
			trial.append({"c": c, "r": r})
			if connected(open, n, trial, targets):
				out = trial
	return out


static func _fits(open: PackedByteArray, n: int, c: Vector2i, r: int, avoid: Array, water: Dictionary, placed: Array) -> bool:
	for a in avoid:
		if c.distance_to(Vector2i(a.x, a.y)) < a.z + r:
			return false
	for p in placed:
		if c.distance_to(p["c"]) < r + p["r"] + 2:
			return false
	var roads := 0
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > r * r:
				continue
			var cc := c + Vector2i(dx, dy)
			if water.has(cc):
				return false
			if open[cc.y * n + cc.x] == 1:
				roads += 1
	return roads >= 6   # touches a road edge, so travellers can blunder in


## True when every target cell is reachable from the first one over road cells outside all territories.
static func connected(open: PackedByteArray, n: int, territories: Array, targets: Array) -> bool:
	var blocked := {}
	for t in territories:
		for dy in range(-t["r"], t["r"] + 1):
			for dx in range(-t["r"], t["r"] + 1):
				if dx * dx + dy * dy <= t["r"] * t["r"]:
					blocked[t["c"] + Vector2i(dx, dy)] = true
	var seen := {targets[0]: true}
	var q: Array = [targets[0]]
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var nb: Vector2i = c + d
			if nb.x < 0 or nb.y < 0 or nb.x >= n or nb.y >= n or seen.has(nb) or open[nb.y * n + nb.x] != 1 or blocked.has(nb):
				continue
			seen[nb] = true
			q.append(nb)
	for t in targets:
		if not seen.has(t):
			return false
	return true


## Turn placement results into live territory dictionaries (G.unknowns) and their red patches.
static func create(spots: Array, canopy: PackedByteArray, n: int, parent: Node3D) -> void:
	G.unknowns.clear()
	for s in spots:
		var c: Vector2i = s["c"]
		var road := 0
		var cano := 0
		for dy in range(-s["r"], s["r"] + 1):
			for dx in range(-s["r"], s["r"] + 1):
				var cc := c + Vector2i(dx, dy)
				if dx * dx + dy * dy <= s["r"] * s["r"] and not canopy.is_empty() and canopy[cc.y * n + cc.x] == 1:
					cano += 1
		for dy in range(-s["r"], s["r"] + 1):
			for dx in range(-s["r"], s["r"] + 1):
				var cc := c + Vector2i(dx, dy)
				if dx * dx + dy * dy <= s["r"] * s["r"] and G.is_open(cc):
					road += 1
		var t := {"c": c, "r": s["r"], "pos": G.cell_center(c), "hp": HP, "alive": true, "next": 0.0, "warn": -1.0,
			"victim": null, "known": [false, false], "canopied": cano * 2 > road, "mesh": null}
		if parent != null:
			var cyl := CylinderMesh.new()
			cyl.top_radius = s["r"] * G.CELL
			cyl.bottom_radius = cyl.top_radius
			cyl.height = 0.05
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.9, 0.1, 0.1, 0.22)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cyl.material = mat
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.position = Vector3(t["pos"].x, 0.12, t["pos"].z)
			mi.visible = false
			parent.add_child(mi)
			t["mesh"] = mi
		G.unknowns.append(t)


static var _acc := 0.0


## Called from G.tick every frame; the rules run every STEP seconds of game time.
static func tick(delta: float) -> void:
	if G.unknowns.is_empty():
		return
	_acc += delta
	if _acc < STEP:
		return
	_acc = 0.0
	step()


static func step() -> void:
	for t in G.unknowns:
		if t["alive"]:
			_reveal_by_sight(t)
			_strike(t)


static func _inside(t: Dictionary, u) -> bool:
	return u.alive and not u.stats.get("air", false) and Vector2(u.position.x - t["pos"].x, u.position.z - t["pos"].z).length() <= t["r"] * G.CELL


static func _reveal_by_sight(t: Dictionary) -> void:
	for u in G.units_near(t["pos"], 45.0):
		if not u.alive or (u.kind != "sensor" and u.kind != "airscout"):
			continue
		if u.kind == "airscout" and t["canopied"]:
			continue   # canopy hides them from aerial scouts too
		if u.position.distance_to(t["pos"]) <= u.sight_now():
			_reveal(t, u.team)


static func _strike(t: Dictionary) -> void:
	if t["warn"] >= 0.0:
		var v = t["victim"]
		if not is_instance_valid(v) or not v.alive or Vector2(v.position.x - t["pos"].x, v.position.z - t["pos"].z).length() > t["r"] * G.CELL + 3.0:
			t["warn"] = -1.0   # it got away
			return
		if G.time >= t["warn"]:
			G.fx.explosion(v.position, 0.5, false)
			G.sfx.play("boom", v.position, -6.0)
			var team: int = v.team
			var nm: String = v.stats["name"]
			v.die()
			_reveal(t, team)
			t["next"] = G.time + COOLDOWN
			t["warn"] = -1.0
			t["victim"] = null
			if team == G.PLAYER and G.hud != null:
				G.hud.message("Something in the forest killed our %s!" % nm, Color(1.0, 0.4, 0.3))
		return
	if G.time < t["next"]:
		return
	var best = null
	var bd := 1.0e9
	for u in G.units_near(t["pos"], t["r"] * G.CELL + 2.0):
		if _inside(t, u):
			var d: float = u.position.distance_to(t["pos"])
			if d < bd:
				bd = d
				best = u
	if best != null:
		t["victim"] = best
		t["warn"] = G.time + WARN_TIME
		G.sfx.play("boom", best.position, -14.0)
		for i in 3:
			G.fx.puff(best.position + Vector3(G.vis_rng.randf_range(-1, 1), 0.5, G.vis_rng.randf_range(-1, 1)), 1.6, Color(0.05, 0.05, 0.05, 0.7), WARN_TIME)
		if best.team == G.PLAYER and G.hud != null:
			G.hud.alert("The trees rustle... get out!", Color(1.0, 0.7, 0.3))


## Mark a territory as known to a team: path costs rise, the player sees the red patch.
static func _reveal(t: Dictionary, team: int) -> void:
	if t["known"][team]:
		return
	t["known"][team] = true
	_set_weights(t, PATH_WEIGHT)
	if team == G.PLAYER and t["mesh"] != null:
		t["mesh"].visible = true
		G.sfx.play("rustle", t["mesh"].position, -4.0)
		if G.hud != null:
			G.hud.alert("Unknowns located: marked in red.", Color(1.0, 0.5, 0.4))


static func _set_weights(t: Dictionary, w: float) -> void:
	for dy in range(-t["r"], t["r"] + 1):
		for dx in range(-t["r"], t["r"] + 1):
			var cc: Vector2i = t["c"] + Vector2i(dx, dy)
			if dx * dx + dy * dy <= t["r"] * t["r"] and G.is_open(cc):
				G.astar.set_point_weight_scale(cc, w)


## A mortar shell (or any heavy blast) landed at p. Returns true if it hurt an Unknown.
static func hit_at(p: Vector3, dmg: float) -> bool:
	for t in G.unknowns:
		if t["alive"] and Vector2(p.x - t["pos"].x, p.z - t["pos"].z).length() <= t["r"] * G.CELL:
			t["hp"] -= dmg
			if t["hp"] <= 0.0:
				t["alive"] = false
				_set_weights(t, 1.0)
				if t["mesh"] != null:
					t["mesh"].visible = false
				if G.hud != null:
					G.hud.alert("An Unknown was destroyed.", Color(0.6, 1.0, 0.6))
			return true
	return false
