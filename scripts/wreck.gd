extends Node3D
## The burnt-out hull of a destroyed vehicle. Harvesters strip it for credits like a
## crystal (it never grows back). It smolders, and rusts away on its own after a while.

const LIFE := 180.0

var amount := 0.0
var is_wreck := true
var _life := LIFE
var _smoke := 0.0

static var _char: StandardMaterial3D


## Takes over the dead unit's model (body) and darkens it.
static func make(body: Node3D, value: float, at: Vector3) -> Node3D:
	var w = load("res://scripts/wreck.gd").new()
	w.amount = value
	w.position = Vector3(at.x, 0.0, at.z)
	G.world.add_child(w)
	if body != null and is_instance_valid(body):
		body.reparent(w, true)
		body.position.y = -0.15
		body.rotation += Vector3(G.vis_rng.randf_range(-0.12, 0.12), G.vis_rng.randf_range(-0.4, 0.4), G.vis_rng.randf_range(-0.12, 0.12))
		w._scorch(body)
	w.add_to_group("wrecks")   # G.tick calls sim_step on this group
	G.crystals.append(w)
	return w


func _scorch(n: Node) -> void:
	if _char == null:
		_char = StandardMaterial3D.new()
		_char.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_char.albedo_color = Color(0.06, 0.05, 0.045, 0.72)
		_char.roughness = 1.0
	if n is GeometryInstance3D:
		n.material_overlay = _char
	for c in n.get_children():
		_scorch(c)


func take(a: float) -> void:
	amount = maxf(0.0, amount - a)
	if amount < 5.0:
		_remove()


## Sim step, called from G.tick: the rust timer runs on the fixed sim clock, so replays and
## saves see the same wreck lifetimes (a render-frame timer drifted between runs).
func sim_step(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		_remove()


func _process(delta: float) -> void:
	if G.paused:
		return
	delta *= G.sim_speed
	if _life < 3.0:
		scale.y = maxf(0.05, _life / 3.0)
	_smoke -= delta
	if _smoke <= 0.0 and _life > LIFE - 40.0:
		_smoke = G.vis_rng.randf_range(0.6, 1.2)
		G.fx.puff(position + Vector3(G.vis_rng.randf_range(-0.6, 0.6), 1.2, G.vis_rng.randf_range(-0.6, 0.6)), 0.5, Color(0.1, 0.1, 0.1, 0.5), 2.0)


func _remove() -> void:
	G.crystals.erase(self)
	queue_free()
