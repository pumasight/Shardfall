# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #172: make high ground readable. DISPLAY ONLY: nothing here changes the sim, saves or replays.
## Texts are built from the G.HIGH_GROUND_* constants, so they always match the real rules.
## F4 switch "high_ground_view" (default on) turns the hover line, ghost hint, card line and damage tag off.

const TAG_GAP_MS := 2500   # one "high ground" tag per victim every 2.5 s, so a firefight stays readable
static var _tag_at := {}    # victim instance id -> ticks_msec of the last tag
static var last_tag := ""   # for the test


static func on() -> bool:
	return G.Features.on("high_ground_view")


static func pct(mult: float) -> int:
	return int(round(absf(mult - 1.0) * 100.0))


## One sentence of what height gives, from the real constants.
static func bonus_words() -> String:
	return "+%d%% range, +%d%% sight, -%d%% damage from shots from below" % [pct(G.HIGH_GROUND_RANGE), pct(G.HIGH_GROUND_SIGHT), pct(G.HIGH_GROUND_DAMAGE)]


## SELECTED card line for a unit standing on raised ground; "" on flat ground or when the switch is off.
static func unit_line(e) -> String:
	if not on() or e == null or e.is_building or G.level_at(e.position) <= 0:
		return ""
	return "On high ground: " + bonus_words()


## Tooltip for the ground under the cursor: "" on flat ground.
static func ground_line(pos: Vector3) -> String:
	var lv := G.level_at(pos)
	if lv <= 0:
		return ""
	if lv == 1:
		return "Ramp (height 1): the only way up this hill. Climb it to hold the high ground."
	return "High ground (height %d): units here get %s." % [lv, bonus_words()]


## World point under a screen point, aware of plateau heights (tries the top first). Vector3.INF when none.
static func ground_point(cam: Camera3D, sp: Vector2) -> Vector3:
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	if absf(d.y) < 0.0001:
		return Vector3.INF
	var heights: Array = [0.0]
	if G.relief:
		heights = [2.8, 1.4, 0.0]
	for h in heights:
		var t: float = (h - o.y) / d.y
		if t < 0.0:
			continue
		var p: Vector3 = o + d * t
		if h == 0.0 or absf(preload("res://scripts/hills.gd").height_at(G.hills, p) - h) < 0.7:
			return p
	return Vector3.INF


## The map note for the briefing / start message; "" when the map has no plateau.
static func map_note() -> String:
	if G.hills.is_empty():
		return ""
	var n: int = G.hills.size()
	return "This map has %d hill%s. Units on top shoot and see farther and take less fire from below; the ramp is the way up." % [n, "" if n == 1 else "s"]


## Called from Entity.take_damage when the height rule cut a shot: a small "high ground" tag floats up from the victim.
static func shot_reduced(victim, attacker) -> void:
	if not on() or G.world == null or not victim.visible:
		return
	var now := Time.get_ticks_msec()
	var id: int = victim.get_instance_id()
	if now - int(_tag_at.get(id, -100000)) < TAG_GAP_MS:
		return
	_tag_at[id] = now
	last_tag = "high ground: -%d%%" % pct(G.HIGH_GROUND_DAMAGE)
	if not G.world.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = "high ground -%d%%" % pct(G.HIGH_GROUND_DAMAGE)
	l.font_size = 40
	l.pixel_size = 0.012
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 12
	l.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
	l.modulate = Color(0.95, 0.85, 0.35)
	G.world.add_child(l)
	l.position = victim.position + Vector3(0.0, 3.2, 0.0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.5, 1.2)
	tw.tween_property(l, "modulate:a", 0.0, 1.2)
	tw.chain().tween_callback(l.queue_free)
