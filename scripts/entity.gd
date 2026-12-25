extends Node3D
## Shared bits for units and buildings: team, health, damage, selection ring.

var team := 0
var kind := ""
var stats: Dictionary = {}
var hp := 100.0
var max_hp := 100.0
var radius := 1.0
var height := 2.0
var alive := true
var hit_quiet := 0.0   # Job change #77: seconds left before a quiet building may mend itself again
var is_building := false
var constructing := false
var armor := "vehicle"
var selected := false
# Rank (#34) and morale (#33) state; rank.gd / morale.gd own the rules.
var rank := 0
var battles := 0
var rank_kills := 0
var rank_pts := 0.0
var fight_t := -999.0
var fight_pending := false
var last_battle_t := -999.0
var last_kill_kind := ""
var last_kill_t := -999.0
var hero_name := ""
var routed := false
var seen := false
var ring: MeshInstance3D

static var _ring_mat: StandardMaterial3D


func setup_ring() -> void:
	if _ring_mat == null:
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.albedo_color = Color(0.4, 1.0, 0.45)
	var t := TorusMesh.new()
	t.inner_radius = radius + 0.15
	t.outer_radius = radius + 0.35
	t.rings = 40
	t.ring_segments = 6
	ring = MeshInstance3D.new()
	ring.mesh = t
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.08
	ring.visible = false
	add_child(ring)


func set_selected(v: bool) -> void:
	var was := selected
	selected = v
	if ring != null:
		ring.visible = v
		var fs: float = G.Features.feel_scale()
		if v and not was and fs > 0.0 and is_inside_tree():   # one short pulse on select (display only)
			ring.scale = Vector3.ONE * (1.0 + 0.5 * fs)
			create_tween().tween_property(ring, "scale", Vector3.ONE, 0.25)


func center() -> Vector3:
	return position + Vector3(0.0, height * 0.5, 0.0)


## Where this entity's shots start. Computed from its own size and the direction to the target, NOT from the
## model's muzzle node: the art look (classic/new) puts that node at different heights, which changed shell
## flight times and so who got hit (hunterkiller test failed in "classic" only; job #94).
func shot_origin(at: Vector3) -> Vector3:
	var to: Vector3 = at - position
	to.y = 0.0
	var fwd: Vector3 = to.normalized() if to.length() > 0.01 else Vector3.FORWARD
	return position + fwd * radius * 0.8 + Vector3(0.0, height * 0.6, 0.0)


func edge_dist(p: Vector3) -> float:
	return maxf(0.0, Vector2(p.x - position.x, p.z - position.z).length() - radius)


func take_damage(amount: float, weapon: String, attacker) -> void:
	if not alive:
		return
	hit_quiet = 10.0
	if G.music != null:
		G.music.note_hit(team)
	var mult := 1.0
	if G.DAMAGE.has(weapon):
		mult = G.DAMAGE[weapon].get(armor, 1.0)
	# High ground: shots coming up from a lower level hurt less.
	if is_instance_valid(attacker) and attacker is Node3D and G.level_at(position) > G.level_at(attacker.position):
		mult *= G.HIGH_GROUND_DAMAGE
		G.HighView.shot_reduced(self, attacker)   # #172: floating tag, display only
	mult *= G.Rank.taken_mult(self)
	mult *= G.Morale.rout_mult(self)
	G.Rank.engaged(self)
	if is_instance_valid(attacker):
		G.Rank.engaged(attacker)
	hp -= amount * mult
	_hit_flash()
	if is_instance_valid(attacker):
		G.Incoming.report(self, attacker)
		G.HitArc.report(self, attacker, amount * mult)
		_on_damaged(attacker)
		G.notify_attacked(self, attacker)
	if hp <= 0.0:
		G.Rank.kill(attacker, self)
		G.Morale.on_death(self, attacker)
		G.Rank.epitaph(self)
		_conscience_kill(weapon, attacker)
		if is_instance_valid(attacker) and "kind" in attacker:
			G.feat_kill(attacker.kind)
		# Job change #36 kill feed: a squad member's kill counts as good work for its officer.
		if is_instance_valid(attacker) and "squad" in attacker and attacker.squad != null:
			attacker.squad.record_kill()
		die()


## Display only: a very short white-ish flash on every mesh when hit (Game feel Off disables it).
var _flashing := false
static var _flash_mat: StandardMaterial3D


func _hit_flash() -> void:
	if _flashing or not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var fs: float = G.Features.feel_scale()
	if fs <= 0.0 or not G.Features.on("flash_cues"):   # #162: default off
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_mat.albedo_color = Color(1, 0.95, 0.85, 0.35 * fs)
	var meshes: Array = find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		if m != ring:
			m.material_overlay = _flash_mat
	_flashing = true
	get_tree().create_timer(0.07).timeout.connect(_end_flash.bind(meshes))


func _end_flash(meshes: Array) -> void:
	_flashing = false
	for m in meshes:
		if is_instance_valid(m):
			m.material_overlay = null


## Job change #92: sniping a medic, or bombs/mines killing a harvester, go in the conscience ledger.
func _conscience_kill(weapon: String, attacker) -> void:
	var by := -1
	var akind := ""
	if is_instance_valid(attacker) and "team" in attacker and "kind" in attacker:
		by = attacker.team
		akind = attacker.kind
	if kind == "medic" and akind == "sniper" and by == 1 - team:
		G.Conscience.record(by, "snipe_medic")
	elif kind == "harvester" and weapon == "mortar" and (akind == "bomber" or by < 0):
		G.Conscience.record(1 - team if by < 0 else by, "bomb_harvester")


func die() -> void:
	if not alive:
		return
	alive = false
	G.lost[team] += 1
	G.stats["bldgs_lost" if G.BUILDINGS.has(kind) else "units_lost"][team] += 1
	preload("res://scripts/drills.gd").note_loss(team, kind)   # #182: score-screen advice
	# Recap (#88 slice 2): a building falling or a costly unit loss goes on the timeline (records only).
	var data: Dictionary = G.BUILDINGS[kind] if G.BUILDINGS.has(kind) else G.UNITS.get(kind, {})
	if G.BUILDINGS.has(kind) or int(data.get("cost", 0)) >= 500:
		G.Recap.note("loss", "you" if team == G.PLAYER else "enemy", "%s lost" % data.get("name", kind))
	_on_die()
	queue_free()


func _on_damaged(_attacker) -> void:
	pass


func _on_die() -> void:
	pass
