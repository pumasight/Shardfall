extends Node3D
## A glowing shard cluster. Harvesters mine it; it slowly grows back.

const Models = preload("res://scripts/models.gd")
const MAX := 400.0

var amount := MAX
var start_amount := MAX   # what the field began with (display only: the quantity bar, #173)
var is_wreck := false
var regrow_mult := 1.0   # random events (#85): 0 = blight, 4 = surge; 1 = normal
var _t := 0.0

static var _mat: StandardMaterial3D
static var _mesh: BoxMesh


func setup(rng: RandomNumberGenerator) -> void:
	add_to_group("crystals")
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.1, 0.5, 1.0)
		_mat.metallic = 0.2
		_mat.roughness = 0.15
		_mat.emission_enabled = true
		_mat.emission = Color(0.15, 0.55, 1.0)
		_mat.emission_energy_multiplier = 1.1
		_mesh = BoxMesh.new()
		_mesh.size = Vector3(0.35, 1.0, 0.35)
	var new_look := Models.art_look() == "new"   # ArtKit facets; same rng draws either way (determinism)
	for i in rng.randi_range(3, 6):
		var mi := MeshInstance3D.new()
		mi.mesh = ArtKit.shard_mesh(i % 3) if new_look else _mesh
		mi.material_override = ArtKit.crystal_material() if new_look else _mat
		var h := rng.randf_range(0.8, 2.0)
		mi.scale = Vector3(1.0, h, 1.0)
		mi.position = Vector3(rng.randf_range(-0.6, 0.6), h * (0.0 if new_look else 0.4), rng.randf_range(-0.6, 0.6))
		mi.rotation = Vector3(rng.randf_range(-0.45, 0.45), rng.randf() * TAU, rng.randf_range(-0.45, 0.45))
		add_child(mi)
	amount = rng.randf_range(250.0, MAX)
	start_amount = amount
	_refresh()


func take(a: float) -> void:
	amount = maxf(0.0, amount - a)
	_refresh()


## Regrowth runs in the fixed sim tick (G.tick calls sim_step), not in _process.
## Frame timing must not change how much ore a harvester finds (determinism).
func sim_step(delta: float) -> void:
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	if amount < MAX:
		amount = minf(MAX, amount + regrow_mult)
		_refresh()


func _refresh() -> void:
	var s := 0.2 + 0.8 * amount / MAX
	scale = Vector3(s, s, s)
	visible = amount >= 5.0 and not G.menu_world_hidden
