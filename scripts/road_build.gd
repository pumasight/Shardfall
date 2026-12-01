# Shardfall - GPL-3.0-or-later
extends RefCounted
## Buildable roads (change #49 step 2). A road order plans a route with roads.gd, then lays it one cell at a
## time; each cell costs credits when it is laid. Trees on the route are cleared (cell opened). Units move faster
## on finished road cells (G.road_cells). Rules are team-neutral: any team may order a road.

const Roads = preload("res://scripts/roads.gd")
const CELL_COST := 8          # credits per plain cell
const TREE_COST := 20         # credits per cell that needs a tree cleared
const LAY_RATE := 2.5         # cells laid per second per job
const SPEED_BONUS := 1.35     # unit speed multiplier on a road cell
const MAX_JOBS := 2           # per team

## Cost of one cell for the planner: -1 = blocked (cliff, building), else a price weight.
static func cell_cost(c: Vector2i) -> float:
	if G.road_cells.has(c):
		return 1.0
	if G.tree_cells.has(c):
		return 4.0
	if not G.is_open(c):
		return -1.0
	return 1.5 if G.road_cells.is_empty() else 2.0

## Order a road from world point a to b for a team. Returns {ok, reason, cells, cost}.
static func order(team: int, a: Vector3, b: Vector3) -> Dictionary:
	if not G.Features.on("roads"):
		return {"ok": false, "reason": "roads are switched off"}
	var mine := 0
	for j in G.road_jobs:
		if j["team"] == team:
			mine += 1
	if mine >= MAX_JOBS:
		return {"ok": false, "reason": "too many road jobs"}
	var plan: Dictionary = Roads.plan(G.N, G.cell_of(a), G.cell_of(b), Callable(cell_cost), func(c): return G.water.has(c), false)
	if not plan["ok"]:
		return {"ok": false, "reason": "no route"}
	var todo: Array = []
	var cost := 0
	for c in plan["path"]:
		if not G.road_cells.has(c):
			todo.append(c)
			cost += TREE_COST if G.tree_cells.has(c) else CELL_COST
	if todo.is_empty():
		return {"ok": false, "reason": "already a road"}
	if G.money[team] < CELL_COST:
		return {"ok": false, "reason": "not enough credits"}
	G.road_jobs.append({"team": team, "cells": todo, "i": 0, "acc": 0.0})
	return {"ok": true, "reason": "", "cells": todo.size(), "cost": cost}

## Called from G.tick. Lays cells at LAY_RATE; a job waits (and tells the team once) when credits run out.
static func tick(delta: float) -> void:
	for j in G.road_jobs.duplicate():
		j["acc"] += delta * LAY_RATE
		while j["acc"] >= 1.0 and j["i"] < j["cells"].size():
			var c: Vector2i = j["cells"][j["i"]]
			var price := TREE_COST if G.tree_cells.has(c) else CELL_COST
			if G.money[j["team"]] < price:
				j["acc"] = 1.0   # wait here
				break
			j["acc"] -= 1.0
			G.money[j["team"]] -= price
			if G.tree_cells.has(c):
				G.tree_cells.erase(c)
				G.set_solid(c, Vector2i.ONE, false)
				if G.tree_mm != null and G.tree_idx.has(c):   # hide the cleared tree's cone
					G.tree_mm.set_instance_transform(G.tree_idx[c], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			G.road_cells[c] = true
			_draw_cell(c)
			j["i"] += 1
		if j["i"] >= j["cells"].size():
			G.road_jobs.erase(j)

static func on_road(p: Vector3) -> bool:
	return not G.road_cells.is_empty() and G.road_cells.has(G.cell_of(p))

## Mud (#81 step 5): at MUD_START the road bonus starts to fall; at full mud a dirt road is slower than open ground.
## Heavy units (not infantry) are also stuck-slow on a fully muddy road. Both teams use this same rule.
const MUD_START := 0.6
const MUD_ROAD_FLOOR := 0.8     # road speed multiplier at full mud (open ground is 1.0)
const MUD_HEAVY_FLOOR := 0.75   # extra multiplier for heavy units at full mud

## Speed multiplier for a unit at p. 1.0 = open ground. Exactly SPEED_BONUS on a dry road (old behaviour).
static func speed_mult(p: Vector3, heavy: bool) -> float:
	if not on_road(p):
		return 1.0
	var m: float = G.Weather.mud_now()
	if m < MUD_START:
		return SPEED_BONUS
	var k := (m - MUD_START) / (1.0 - MUD_START)
	var mult := lerpf(SPEED_BONUS, MUD_ROAD_FLOOR, k)
	if heavy:
		mult *= lerpf(1.0, MUD_HEAVY_FLOOR, k)
	return mult

static var _quad: QuadMesh
static var _mat: StandardMaterial3D

## A flat dirt quad on the ground for one finished cell (cheap: shared mesh and material, no shadows).
static func _draw_cell(c: Vector2i) -> void:
	if G.world == null:
		return
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(G.CELL, G.CELL)
		_quad.orientation = PlaneMesh.FACE_Y
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.5, 0.4, 0.27)
		_mat.roughness = 1.0
	var m := MeshInstance3D.new()
	m.mesh = _quad
	m.material_override = _mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	G.world.add_child(m)
	m.position = G.cell_center(c) + Vector3(0, 0.05, 0)
