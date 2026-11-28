extends Node3D
## A tank shell or rocket in flight. Damage lands when it arrives.

var target = null
var aim := Vector3.ZERO
var spd := 60.0
var dmg := 0.0
var weapon := ""
var shooter = null
var team := -1
var homing := false
var life := 3.0
var trail_t := 0.0


func _physics_process(delta: float) -> void:
	if G.paused:
		return
	delta *= G.sim_speed
	life -= delta
	if homing and target != null and is_instance_valid(target) and target.alive:
		aim = target.center()
	var to := aim - position
	var d := to.length()
	var step := spd * delta
	if d <= step or life <= 0.0:
		position = aim
		_hit()
		return
	var dir := to / d
	position += dir * step
	if absf(dir.y) < 0.98:
		basis = Basis.looking_at(dir, Vector3.UP)
	if homing:
		trail_t -= delta
		if trail_t <= 0.0:
			trail_t = 0.03
			G.fx.puff(position, 0.22, Color(0.75, 0.75, 0.75, 0.55), 0.7)


func _hit() -> void:
	if target != null and is_instance_valid(target) and target.alive:
		if target.center().distance_to(position) < target.radius + 1.6:
			target.take_damage(dmg, weapon, shooter)
	if weapon == "shell":
		for u in G.units_near(position, 2.5):
			if u != target and u.alive and u.team != team:
				u.take_damage(dmg * 0.35, weapon, shooter)
	G.fx.explosion(position, 0.45 if weapon == "shell" else 0.6, false)
	queue_free()
