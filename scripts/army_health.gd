# Shardfall - GPL-3.0-or-later
extends Control
## Tim 2026-12-24: how the army is doing, at a glance. A short three-colour bar (fine, hurt, badly hurt) sits over the
## Barracks for the soldiers and over the War Factory for the vehicles, only while something is hurt. Click it to
## select the hurt ones. Display only: it reads hp and uses the normal selection.

const HURT := 0.8    # below this share of full health a unit counts as hurt
const BAD := 0.35    # below this, badly hurt
const WIDE := 110.0

var main
var boxes := {}   # "barracks" / "factory" -> Button
var counts := {}  # same keys -> [fine, hurt, badly]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for kind in ["barracks", "factory"]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 12)
		b.custom_minimum_size = Vector2(WIDE, 26)
		b.tooltip_text = "Click to select the hurt %s" % ("soldiers" if kind == "barracks" else "vehicles")
		b.visible = false
		b.pressed.connect(select_hurt.bind(kind))
		b.draw.connect(_draw_bar.bind(b, kind))
		add_child(b)
		boxes[kind] = b
		counts[kind] = [0, 0, 0]


## The player's living units that this building's summary is about.
func _units(kind: String) -> Array:
	return G.units_of(G.PLAYER).filter(func(u): return is_instance_valid(u) and u.alive and (u.armor == "infantry") == (kind == "barracks"))


func hurt_units(kind: String) -> Array:
	return _units(kind).filter(func(u): return u.hp < u.max_hp * HURT)


func select_hurt(kind: String) -> void:
	var list := hurt_units(kind)
	if list.is_empty():
		return
	main._clear_sel()
	for u in list:
		main._add_sel(u)


## Called every frame by hud.gd.
func refresh() -> void:
	for kind in boxes:
		var b: Button = boxes[kind]
		var at = G.nearest_building(G.PLAYER, kind, Vector3.ZERO)
		var c := [0, 0, 0]
		for u in _units(kind):
			var f: float = u.hp / u.max_hp
			c[2 if f < BAD else (1 if f < HURT else 0)] += 1
		if c != counts[kind]:
			counts[kind] = c
			b.text = "%d hurt%s\n" % [c[1] + c[2], ", %d badly" % c[2] if c[2] > 0 else ""]   # the bar sits on the empty line
			b.queue_redraw()
		b.visible = at != null and c[1] + c[2] > 0 and not G.game_over
		if b.visible:
			_place(b, at)


func _place(b: Button, at) -> void:
	if main.cam == null or main.cam.cam == null:
		return
	var wp: Vector3 = at.position + Vector3(0.0, at.height + 0.8, 0.0)
	if main.cam.cam.is_position_behind(wp):
		b.visible = false
		return
	b.reset_size()
	var sp: Vector2 = main.cam.cam.unproject_position(G.lifted(wp))
	b.position = sp - Vector2(b.size.x * 0.5, b.size.y + 6.0)   # just above the building's own health bar


func _draw_bar(b: Button, kind: String) -> void:
	var c: Array = counts[kind]
	var total: int = c[0] + c[1] + c[2]
	if total == 0:
		return
	var x := 6.0
	var w: float = b.size.x - 12.0
	var cols := [Color(0.3, 0.9, 0.3), Color(0.95, 0.8, 0.2), Color(0.95, 0.25, 0.2)]
	for i in 3:
		var part: float = w * float(c[i]) / float(total)
		b.draw_rect(Rect2(x, b.size.y - 10.0, part, 6.0), cols[i])
		x += part
