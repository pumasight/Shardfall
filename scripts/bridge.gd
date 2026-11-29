# Shardfall - GPL-3.0-or-later
extends "res://scripts/entity.gd"
## A bridge over the river (change #48 step 2). Its cells are water cells that ground
## units can cross while it stands. When it falls the cells turn back into water and
## any unit standing on them dies. Kept out of G.buildings for now, so enemy targeting
## does not see it yet (a later step adds that).

const Models = preload("res://scripts/models.gd")

var cells: Array = []   # Vector2i cells this bridge covers


func init(c_cells: Array, t: int) -> void:
	kind = "bridge"
	team = t
	is_building = true
	armor = "building"
	stats = {"name": "Bridge"}
	cells = c_cells
	var mid := Vector3.ZERO
	for c in cells:
		mid += G.cell_center(c)
	position = mid / float(cells.size())
	position.y = 0.0
	radius = 3.0
	height = 1.0
	max_hp = 400.0
	hp = max_hp
	var plank := Models.mat(Color(0.45, 0.32, 0.18), 0.0, 0.8)
	for c in cells:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(G.CELL, 0.25, G.CELL)
		box.material = plank
		m.mesh = box
		m.position = G.cell_center(c) - position + Vector3(0.0, 0.3, 0.0)
		add_child(m)
	for c in cells:
		G.set_solid(c, Vector2i.ONE, false)
	G.bridges.append(self)


func die() -> void:
	if not alive:
		return
	alive = false
	G.bridges.erase(self)
	for c in cells:
		G.set_solid(c, Vector2i.ONE, true)
	# Anyone on the planks goes into the river.
	for u in G.units.duplicate():
		if is_instance_valid(u) and cells.has(G.cell_of(u.position)):
			u.take_damage(99999.0, "bullet", null)
	if visible and G.fx != null:
		G.fx.explosion(position + Vector3(0.0, 1.5, 0.0), 2.5, true)
	visible = false
