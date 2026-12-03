# Shardfall - GPL-3.0-or-later
extends Node
## Change #103 step 2: draws things on top of the raised plateaus. The sim stays flat (every position keeps
## y=0), so only the CHILDREN of units, buildings, wrecks and projectiles are moved up. Replays stay equal.

const BASE := "lift_base"   # child y without the lift
const SET := "lift_set"     # child y as we last wrote it


func _init() -> void:
	process_priority = 1000   # after every script that sets its own child heights


func _process(_delta: float) -> void:
	for list in [G.units, G.buildings, G.crystals]:
		for e in list:
			if is_instance_valid(e):
				raise(e, G.ground_y(e.position))
	for p in get_tree().get_nodes_in_group("projectiles"):
		raise(p, _shot_height(p))


## A shot slides from the height under the shooter to the height under its aim, so it never jumps at a cliff.
static func _shot_height(p: Node3D) -> float:
	var from: Vector3 = p.get_meta("from")
	var a := from.distance_to(p.position)
	var b: float = p.position.distance_to(p.aim)
	return lerpf(G.ground_y(from), G.ground_y(p.aim), a / maxf(a + b, 0.001))


static func raise(e: Node3D, h: float) -> void:
	for c in e.get_children():
		if not c is Node3D:
			continue
		var y: float = c.position.y
		# If someone else wrote the height since our last pass, that value is the new base.
		if c.has_meta(SET) and is_equal_approx(y, c.get_meta(SET)):
			y = c.get_meta(BASE)
		elif h == 0.0 and not c.has_meta(SET):
			continue
		c.position.y = y + h
		c.set_meta(BASE, y)
		c.set_meta(SET, c.position.y)


## The global position of n as if nothing were lifted. The sim uses this for muzzle points, so shots are
## bit-for-bit the same with the relief on or off.
static func flat_global(n: Node3D) -> Vector3:
	var p: Node = n
	while p != null and not p.has_meta(SET):
		p = p.get_parent()
	if p == null or not is_equal_approx(p.position.y, p.get_meta(SET)):
		return n.global_position
	var lifted: float = p.position.y
	p.position.y = p.get_meta(BASE)
	var out := n.global_position
	p.position.y = lifted
	return out
