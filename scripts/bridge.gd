# Shardfall - GPL-3.0-or-later
extends "res://scripts/entity.gd"
## A bridge over the river (change #48 step 2). Its cells are water cells that ground
## units can cross while it stands. When it falls the cells turn back into water and
## any unit standing on them dies. It is in G.buildings (step 3), so enemy targeting,
## splash and the building loops see it like any building. It has no sight of its own.

const Models = preload("res://scripts/models.gd")

var cells: Array = []   # Vector2i cells this bridge covers
var cell0 := Vector2i.ZERO   # building-style bounding box (see init)
var size := Vector2i.ONE


func init(c_cells: Array, t: int) -> void:
	kind = "bridge"
	team = t
	is_building = true
	armor = "building"
	stats = {"name": "Bridge", "sight": 0.0, "power": 0}  # power 0: g.gd sums power over G.buildings
	cells = c_cells
	# Building loops read cell0/size as a bounding box (minimap, clicks, placement checks).
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	for c in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	cell0 = lo
	size = hi - lo + Vector2i.ONE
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
		if Models.art_look() == "new":   # steel deck with rails and lights (display only)
			m.mesh = ArtKit.deck_mesh(G.CELL, G.CELL)
			m.material_override = ArtKit.vertex_material()
		m.position = G.cell_center(c) - position + Vector3(0.0, 0.3 + (0.125 if Models.art_look() == "new" else 0.0), 0.0)
		add_child(m)
	for c in cells:
		G.set_solid(c, Vector2i.ONE, false)
	G.bridges.append(self)
	G.buildings.append(self)


## G.tick calls sim_step on every entry in G.buildings. A bridge has nothing to
## update per tick (it only reacts when it dies), so this is a deliberate no-op.
func sim_step(_delta: float) -> void:
	pass


## Building loops (g.gd find_enemy) ask this; a bridge is never hidden.
func concealed() -> bool:
	return false


func die() -> void:
	if not alive:
		return
	alive = false
	G.bridges.erase(self)
	G.buildings.erase(self)
	for c in cells:
		G.set_solid(c, Vector2i.ONE, true)
	# Anyone on the planks goes into the river.
	for u in G.units.duplicate():
		if is_instance_valid(u) and cells.has(G.cell_of(u.position)):
			u.take_damage(99999.0, "bullet", null)
	if visible and G.fx != null:
		G.fx.explosion(position + Vector3(0.0, 1.5, 0.0), 2.5, true)
	visible = false
