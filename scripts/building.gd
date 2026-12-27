class_name Building
extends "res://scripts/entity.gd"
## A structure. Rises from the ground while being built. Turrets shoot;
## the barracks and factory send new units to a rally point.

const Models = preload("res://scripts/models.gd")

var size := Vector2i(2, 2)
var cell0 := Vector2i.ZERO
var built := 1.0
var rally := Vector3.ZERO
var rally_custom := false   # #175: true once the player chose a rally point (then it is used as is)
const FORWARD_RALLY := 14.0   # #175: new vehicles wait this far from the factory door, toward the crystals
var parts: Dictionary = {}
var head: Node3D
var muzzle: Node3D
var vis: Node3D
var cooldown := 0.0
var target = null
var think_t := 0.0
var smoke_t := 0.0
# Popup turret state (Job change #38): up_t 0 = hidden underground, 1 = fully up.
var up_t := 0.0
var wake_t := 0.0     # counts down the 0.5 s warning after an enemy comes close
var idle_t := 0.0     # seconds since an enemy was last in range
var hatch: MeshInstance3D


func init(k: String, t: int, c0: Vector2i, instant: bool) -> void:
	kind = k
	team = t
	is_building = true
	armor = "building"
	stats = G.BUILDINGS[k]
	size = stats["size"]
	cell0 = c0
	position = Vector3((c0.x + size.x * 0.5) * G.CELL, 0.0, (c0.y + size.y * 0.5) * G.CELL)
	radius = maxf(size.x, size.y) * G.CELL * 0.5
	height = 4.0
	max_hp = stats["hp"]
	hp = max_hp
	vis = Node3D.new()
	add_child(vis)
	parts = Models.build_building(vis, k, G.TEAM_COLORS[t])
	head = parts.get("head")
	muzzle = parts.get("muzzle")
	setup_ring()
	G.set_solid(c0, size, true)
	var to_center := Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5) - exit_point()
	rally = exit_point() + to_center.normalized() * 6.0
	if instant:
		built = 1.0
	else:
		built = 0.0
		constructing = true
		hp = max_hp * 0.1
	vis.scale.y = maxf(0.03, built)
	seen = t == G.PLAYER
	if stats.has("popup"):
		_make_hatch()


## #175: where a new unit goes. Barracks and a factory with a player-chosen point use `rally`; a plain factory
## sends vehicles out toward the nearest crystal field so the tanks are the mobile force, not a base guard.
func spawn_rally() -> Vector3:
	if rally_custom or kind != "factory":
		return rally
	var best = null
	var bd := INF
	for c in get_tree().get_nodes_in_group("crystals"):
		if c.amount > 0.0 and c.position.distance_to(position) < bd:
			bd = c.position.distance_to(position)
			best = c
	if best == null:
		return rally
	var ex := exit_point()
	var dir: Vector3 = (best.position - ex).normalized()
	return G.cell_center(G.nearest_open(G.cell_of(ex + dir * minf(FORWARD_RALLY, bd * 0.5))))


## True while a popup turret is retracted: not targetable by anyone (enemy units, towers, AI).
func concealed() -> bool:
	return stats.has("popup") and not constructing and up_t < 0.5


func _make_hatch() -> void:
	var m := CylinderMesh.new()
	m.top_radius = radius * 0.8
	m.bottom_radius = radius * 0.8
	m.height = 0.12
	hatch = MeshInstance3D.new()
	hatch.mesh = m
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.18, 0.2, 0.22)
	hatch.material_override = mt
	hatch.position.y = 0.06
	hatch.visible = false
	add_child(hatch)


## Rises when an enemy is inside its range, sinks again after POPUP_HIDE_AFTER seconds without one.
func _popup(delta: float) -> void:
	var rng: float = stats["range"]
	var near := false
	for u in G.units_near(position, rng + 2.0):
		if u.team != team and u.alive and u.edge_dist(position) <= rng and not (u.kind == "scout" and u.edge_dist(position) > G.SCOUT_STEALTH):
			near = true
			break
	if near:
		idle_t = 0.0
		if up_t < 1.0:
			wake_t += delta
	else:
		idle_t += delta
		wake_t = 0.0
	if near and wake_t >= G.POPUP_RISE_TIME * 0.5:
		up_t = minf(1.0, up_t + delta / (G.POPUP_RISE_TIME * 0.5))
	elif idle_t >= G.POPUP_HIDE_AFTER:
		up_t = maxf(0.0, up_t - delta / G.POPUP_RISE_TIME)
	vis.position.y = -(height - 0.4) * (1.0 - up_t)
	vis.visible = up_t > 0.02
	hatch.visible = team == G.PLAYER or up_t > 0.02
	if up_t < 1.0:
		target = null


## Lab only (SHARDFALL_TEST=aivai): team A's start is a point mirror of team B's, so its dock and exit
## offsets are mirrored too (otherwise they face the map edge, away from its crystal fields).
func _mirror_sign() -> float:
	return -1.0 if G.LAB_MIRROR and team == G.PLAYER else 1.0


func exit_point() -> Vector3:
	var p := position + Vector3(0.0, 0.0, _mirror_sign() * (size.y * G.CELL * 0.5 + 1.5))
	return G.cell_center(G.nearest_open(G.cell_of(p)))


func dock_point() -> Vector3:
	var m := _mirror_sign()
	return position + Vector3(m * G.CELL, 0.0, m * (size.y * G.CELL * 0.5 + 1.2))


## Visuals only (spin, smoke, construction scale). All state changes live in sim_step().
func _process(delta: float) -> void:
	if G.paused or not alive or G.game_over:
		return
	if constructing:
		vis.scale.y = maxf(0.03, built)
		return
	delta *= G.sim_speed
	if parts.has("spin"):
		parts["spin"].rotation.y += delta * 1.3
	if hp < max_hp * 0.5 and visible:
		smoke_t -= delta
		if smoke_t <= 0.0:
			smoke_t = 0.35 if hp > max_hp * 0.25 else 0.15
			var off := Vector3(G.vis_rng.randf_range(-1.5, 1.5), 3.0, G.vis_rng.randf_range(-1.5, 1.5))
			if Models.art_look() == "new":
				# Damage state in the palette: dark smoke, plus orange embers when nearly dead.
				G.fx.puff(position + off, 0.7, Color(ArtPalette.BURNT, 0.65), 1.8)
				if hp <= max_hp * 0.25:
					G.fx.puff(position + off * 0.5, 0.35, Color(ArtPalette.GLOW_ORANGE, 0.8), 0.6)
			else:
				G.fx.puff(position + off, 0.7, Color(0.12, 0.12, 0.12, 0.6), 1.8)


## Determinism: construction, turrets, repair, popup and auto-mend run in the fixed sim tick
## (G.tick calls this for every building), not in _process, so frame timing cannot change them.
func sim_step(delta: float) -> void:
	if not alive or G.game_over:
		return
	if constructing:
		var spd := 1.0 if G.has_power(team) else 0.5
		var t: float = stats["time"]
		built += delta * spd / t
		hp = minf(max_hp, hp + max_hp * 0.9 * delta * spd / t)
		if built >= 1.0:
			built = 1.0
			constructing = false
			_complete()
		vis.scale.y = maxf(0.03, built)
		return
	if stats.has("popup"):
		_popup(delta)
		if up_t >= 1.0:
			_turret(delta)
	elif stats.has("range"):
		_turret(delta)
	if kind == "factory":
		_repair(delta)
	_mend(delta)


var _repair_t := 0.0
var _mend_t := 0.0
const MEND_RATE := 0.01   # Job change #77: share of max HP per second for a quiet building (credits paid)


## Job change #77 auto-repair: a building not hit for 10 s, with no enemy within 30 m, slowly mends itself
## and pays for it. Any hit stops it at once.
func _mend(delta: float) -> void:
	hit_quiet = maxf(0.0, hit_quiet - delta)
	_mend_t -= delta
	if _mend_t > 0.0 or constructing or hit_quiet > 0.0 or hp >= max_hp:
		return
	_mend_t = 1.0
	if not G.Features.on("autorepair") or G.find_enemy(team, position, 30.0, false) != null:
		return
	var amt := minf(max_hp * MEND_RATE, max_hp - hp)
	var cost := int(ceil(amt * G.REPAIR_COST))
	if G.money[team] < cost:
		return
	G.money[team] -= cost
	hp += amt


## Fixes up damaged vehicles parked near the War Factory, for a few credits.
func _repair(delta: float) -> void:
	_repair_t -= delta
	if _repair_t > 0.0:
		return
	_repair_t = 0.5
	for u in G.units_near(position, G.REPAIR_RANGE + 4.0):
		if u.team != team or u.armor != "vehicle" or u.hp >= u.max_hp or u.moving:
			continue
		if u.position.distance_to(position) > G.REPAIR_RANGE:
			continue
		var amt: float = minf(u.max_hp * G.REPAIR_RATE * 0.5, u.max_hp - u.hp)
		var cost := int(ceil(amt * G.REPAIR_COST))
		if G.money[team] < cost:
			return
		G.money[team] -= cost
		u.hp += amt
		if u.visible:
			G.fx.repair_spark(u.center())


func _complete() -> void:
	if team == G.PLAYER and G.hud != null:
		G.hud.message("%s complete" % stats["name"], Color(0.6, 0.85, 1.0))
		G.hud.bounce_button(kind)
		if G.sfx != null:
			G.sfx.play("chime")
	if kind == "refinery":
		G.world.spawn_unit("harvester", team, dock_point(), null)


func _turret(delta: float) -> void:
	cooldown -= delta
	think_t -= delta
	var rng: float = stats["range"]
	if think_t <= 0.0:
		think_t = 0.3
		if target == null or not is_instance_valid(target) or not target.alive or target.edge_dist(position) > rng or G.bridge_spared(team, target):
			# Team-B turrets used to fire at fogged units while the player's needed sight (asymmetry found in session 85).
			target = G.find_enemy(team, position, rng, team == G.PLAYER or G.FAIR_TURRETS)
	if G.Truce.active or target == null or not is_instance_valid(target):
		target = null
		return
	var to: Vector3 = target.position - position
	var want := atan2(to.x, to.z)
	head.rotation.y = lerp_angle(head.rotation.y, want, minf(1.0, 5.0 * delta))
	if absf(wrapf(want - head.rotation.y, -PI, PI)) < 0.15 and cooldown <= 0.0:
		cooldown = float(stats["rof"]) * (1.0 if G.has_power(team) else 2.0)
		G.fx.fire(stats["weapon"], shot_origin(target.position), target, stats["dmg"], self)


func _on_die() -> void:
	G.set_solid(cell0, size, false)
	G.buildings.erase(self)
	# Rubble worth a share of the price, for harvesters to scavenge (switch: harvester_scrap).
	if G.Features.on("harvester_scrap") and float(stats.get("cost", 0)) > 0.0:
		preload("res://scripts/wreck.gd").make(null, float(stats["cost"]) * G.RUBBLE, position)
	if visible:
		for i in 3:
			var off := Vector3(G.vis_rng.randf_range(-radius, radius) * 0.6, 1.5, G.vis_rng.randf_range(-radius, radius) * 0.6)
			G.fx.explosion(position + off, 1.6, true)
		G.fx.scorch(position, radius * 1.2)
	if G.hud != null:
		if team == G.PLAYER:
			G.hud.message("%s destroyed" % stats["name"], Color(1.0, 0.4, 0.3))
		elif seen:
			G.hud.alert("Enemy %s destroyed!" % stats["name"], Color(0.6, 1.0, 0.6))
