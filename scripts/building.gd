extends "res://scripts/entity.gd"
## A structure. Rises from the ground while being built. Turrets shoot;
## the barracks and factory send new units to a rally point.

const Models = preload("res://scripts/models.gd")

var size := Vector2i(2, 2)
var cell0 := Vector2i.ZERO
var built := 1.0
var rally := Vector3.ZERO
var parts: Dictionary = {}
var head: Node3D
var muzzle: Node3D
var vis: Node3D
var cooldown := 0.0
var target = null
var think_t := 0.0
var smoke_t := 0.0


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


func exit_point() -> Vector3:
	var p := position + Vector3(0.0, 0.0, size.y * G.CELL * 0.5 + 1.5)
	return G.cell_center(G.nearest_open(G.cell_of(p)))


func dock_point() -> Vector3:
	return position + Vector3(G.CELL, 0.0, size.y * G.CELL * 0.5 + 1.2)


func _process(delta: float) -> void:
	if G.paused:
		return
	delta *= G.sim_speed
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
	if parts.has("spin"):
		parts["spin"].rotation.y += delta * 1.3
	if hp < max_hp * 0.5 and visible:
		smoke_t -= delta
		if smoke_t <= 0.0:
			smoke_t = 0.35 if hp > max_hp * 0.25 else 0.15
			var off := Vector3(randf_range(-1.5, 1.5), 3.0, randf_range(-1.5, 1.5))
			G.fx.puff(position + off, 0.7, Color(0.12, 0.12, 0.12, 0.6), 1.8)
	if stats.has("range"):
		_turret(delta)
	if kind == "factory":
		_repair(delta)


var _repair_t := 0.0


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
	if kind == "refinery":
		G.world.spawn_unit("harvester", team, dock_point(), null)


func _turret(delta: float) -> void:
	cooldown -= delta
	think_t -= delta
	var rng: float = stats["range"]
	if think_t <= 0.0:
		think_t = 0.3
		if target == null or not is_instance_valid(target) or not target.alive or target.edge_dist(position) > rng:
			target = G.find_enemy(team, position, rng, team == G.PLAYER)
	if target == null or not is_instance_valid(target):
		target = null
		return
	var to: Vector3 = target.position - position
	var want := atan2(to.x, to.z)
	head.rotation.y = lerp_angle(head.rotation.y, want, minf(1.0, 5.0 * delta))
	if absf(wrapf(want - head.rotation.y, -PI, PI)) < 0.15 and cooldown <= 0.0:
		cooldown = float(stats["rof"]) * (1.0 if G.has_power(team) else 2.0)
		G.fx.fire(stats["weapon"], muzzle.global_position, target, stats["dmg"], self)


func _on_die() -> void:
	G.set_solid(cell0, size, false)
	G.buildings.erase(self)
	if visible:
		for i in 3:
			var off := Vector3(randf_range(-radius, radius) * 0.6, 1.5, randf_range(-radius, radius) * 0.6)
			G.fx.explosion(position + off, 1.6, true)
		G.fx.scorch(position, radius * 1.2)
	if G.hud != null:
		if team == G.PLAYER:
			G.hud.message("%s destroyed" % stats["name"], Color(1.0, 0.4, 0.3))
		elif seen:
			G.hud.message("Enemy %s destroyed!" % stats["name"], Color(0.6, 1.0, 0.6))
