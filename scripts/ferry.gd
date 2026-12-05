# Shardfall - GPL-3.0-or-later
extends Node3D
const Models = preload("res://scripts/models.gd")
## A ferry raft across the river (change #48 step 4). It is NOT a building: no HP, no
## targeting, nothing to build. It has two dock cells, one on each bank.
##
## A ground unit with no land route to its goal (unit._set_path asks G.ferry_for) walks to
## the near dock. When the raft is at that dock and the unit is there, the raft takes it
## aboard (unit.riding = this), sails to the far dock, and puts it ashore. The unit then
## resumes its move order from the far bank. One raft, one crossing at a time.

const SPEED := 6.0      # metres per second on the water
const BOARD_R := 3.0    # how close a unit must be to a dock to board

var docks: Array = []   # two Vector3 land points, index 0 and 1
var at := 0             # dock index the raft is at (or left from, while moving)
var moving := false
var to := 0
var riders: Array = []


func init(d0: Vector3, d1: Vector3) -> void:
	docks = [d0, d1]
	position = d0
	position.y = 0.2
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.2, 0.3, 4.0)
	box.material = StandardMaterial3D.new()
	box.material.albedo_color = Color(0.45, 0.32, 0.18)
	m.mesh = box
	if Models.art_look() == "new":
		m.mesh = ArtKit.deck_mesh(2.2, 4.0)
		m.material_override = ArtKit.vertex_material()
		m.position.y = 0.125
	add_child(m)
	G.ferries.append(self)


## Returns the dock index a unit should walk to so this raft can carry it to goal, or -1.
## Needs a land route from the unit to that dock and from the other dock to the goal.
func dock_for(from: Vector3, goal: Vector3) -> int:
	for i in 2:
		if not G.has_route(from, docks[i]):
			continue
		if G.has_route(docks[1 - i], goal):
			return i
	return -1


func _physics_process(delta: float) -> void:
	if G.paused or G.game_over:
		return
	delta *= G.sim_speed
	riders = riders.filter(func(u): return is_instance_valid(u) and u.alive and u.riding == self)
	if moving:
		var goal: Vector3 = docks[to]
		goal.y = position.y
		var to_goal: Vector3 = goal - position
		var d: float = to_goal.length()
		if d <= SPEED * delta:
			position = goal
			at = to
			moving = false
			_unload()
		else:
			position += to_goal / d * SPEED * delta
		for u in riders:
			u.position = Vector3(position.x, 0.0, position.z)
		return
	# At a dock: take aboard every unit waiting here that wants this crossing.
	for u in G.units:
		if not is_instance_valid(u) or not u.alive or u.riding != null or u.ferry_goal == null:
			continue
		var fg: Dictionary = u.ferry_goal
		if fg["f"] != self or fg["dock"] != at:
			continue
		if u.position.distance_to(docks[at]) > BOARD_R:
			continue
		u.riding = self
		riders.append(u)
	if not riders.is_empty():
		moving = true
		to = 1 - at
		position = docks[at]
		position.y = 0.2


func _unload() -> void:
	for u in riders:
		if not is_instance_valid(u):
			continue
		u.riding = null
		var goal = u.ferry_goal["p"] if u.ferry_goal != null else null
		u.ferry_goal = null
		u.position = docks[at]
		if goal != null:
			u._set_path(goal)
	riders.clear()
