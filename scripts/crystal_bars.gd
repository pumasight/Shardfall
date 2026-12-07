# Shardfall - GPL-3.0-or-later
extends RefCounted
## Job change #173: a quantity-left bar above each crystal FIELD (the whole cluster), like a damage meter.
## DISPLAY ONLY: reads crystal amounts, never changes the sim, saves or replays.
## F4 switch "crystal_bars" turns it off; the options button picks "always" or "near" (damaged, or a harvester close).

const LINK := 9.0        # shard clusters closer than this belong to one field (m)
const NEAR := 26.0       # "near" mode: a selected harvester this close shows the bar (m)
const LIFT := 3.4        # bar height above the ground (m)
const WIDTH := 58.0
const MODES := ["always", "near"]
const BLUE := Color(0.25, 0.62, 1.0)
const YELLOW := Color(0.95, 0.85, 0.2)
const ORANGE := Color(0.96, 0.55, 0.15)
const RED := Color(0.92, 0.2, 0.18)

static var _fields: Array = []
static var _sig := -1
static var _known := {}      # field key -> last amount seen while in sight (for fogged fields)
static var last_tip := ""    # for the test


static func on() -> bool:
	return G.Features.on("crystal_bars")


static func mode() -> String:
	var v := str(G.Features.load_state().get("field_bars_mode", "always"))
	return v if v in MODES else "always"


static func set_mode(v: String) -> void:
	var d: Dictionary = G.Features.load_state()
	d["field_bars_mode"] = v
	G.Features.save_state(d)


static func next_mode(cur: String) -> String:
	return MODES[(MODES.find(cur) + 1) % MODES.size()]


## Bar colour by share left. Steady colours, never flashing.
static func colour(frac: float) -> Color:
	if frac >= 0.6:
		return BLUE
	if frac >= 0.35:
		return YELLOW
	if frac >= 0.15:
		return ORANGE
	return RED


## Fields = connected groups of live shard clusters (wrecks are not fields). Cached until the crystal list changes.
static func fields() -> Array:
	var nodes: Array = []
	for c in G.crystals:
		if is_instance_valid(c) and not c.is_wreck:
			nodes.append(c)
	var first: int = nodes[0].get_instance_id() % 1000 if nodes.size() > 0 else 0
	var sig: int = nodes.size() * 7919 + first
	if sig == _sig:
		return _fields
	_sig = sig
	_fields = []
	var left: Array = nodes.duplicate()
	while not left.is_empty():
		var group: Array = [left.pop_back()]
		var i := 0
		while i < group.size():
			var a = group[i]
			i += 1
			for j in range(left.size() - 1, -1, -1):
				if Vector2(a.position.x - left[j].position.x, a.position.z - left[j].position.z).length() <= LINK:
					group.append(left[j])
					left.remove_at(j)
		var centre := Vector3.ZERO
		for n in group:
			centre += n.position
		_fields.append({"nodes": group, "centre": centre / float(group.size()), "key": group[0].get_instance_id()})
	return _fields


static func reset() -> void:
	_sig = -1
	_fields = []
	_known.clear()


## {left, start, frac, empty, live, seen, harvesters} for one field. `vis` = shroud state of the field centre.
static func info(f: Dictionary, vis: int) -> Dictionary:
	var left := 0.0
	var start := 0.0
	var harv := 0
	for n in f["nodes"]:
		if not is_instance_valid(n):
			continue
		left += n.amount
		start += maxf(n.start_amount, n.amount)
	var live: bool = vis == 2
	var seen: bool = vis != 0
	if live:
		_known[f["key"]] = left
	elif seen and _known.has(f["key"]):
		left = _known[f["key"]]   # last known amount, not the secret current one
	if live:
		for u in G.units:
			if is_instance_valid(u) and u.alive and u.team == G.PLAYER and u.kind == "harvester" and u.crystal != null and f["nodes"].has(u.crystal):
				harv += 1
	var frac := clampf(left / maxf(start, 1.0), 0.0, 1.0)
	return {"left": left, "start": start, "frac": frac, "empty": left < 5.0, "live": live, "seen": seen, "harvesters": harv}


static func text_for(f: Dictionary, vis: int) -> String:
	var i := info(f, vis)
	if not i["seen"]:
		return ""
	if i["empty"]:
		return "Crystal field: used up"
	var t := "Crystal field: %s of %s left" % [_n(i["left"]), _n(i["start"])]
	if not i["live"]:
		return t + " (last seen)"
	return t + (", %d harvester%s working it" % [i["harvesters"], "" if i["harvesters"] == 1 else "s"])


static func _n(v: float) -> String:
	var s := str(int(round(v)))
	var out := ""
	for k in s.length():
		if k > 0 and (s.length() - k) % 3 == 0:
			out += ","
		out += s[k]
	return out


static func field_of(node) -> Dictionary:
	for f in fields():
		if f["nodes"].has(node):
			return f
	return {}


## Does "near" mode show this field? Damaged (some taken) or a selected harvester close.
static func near_shown(f: Dictionary, i: Dictionary, selected: Array) -> bool:
	if i["frac"] < 0.995:
		return true
	for u in selected:
		if is_instance_valid(u) and u.get("kind") == "harvester":
			if Vector2(u.position.x - f["centre"].x, u.position.z - f["centre"].z).length() <= NEAR:
				return true
	return false


static func draw(canvas: Control, cam: Camera3D, main) -> void:
	if not on():
		return
	var near_mode: bool = mode() == "near"
	var cb: bool = G.Features.colourblind()
	var font := ThemeDB.fallback_font
	var shroud_on: bool = main.shroud != null
	for f in fields():
		var vis := 2
		if shroud_on and G.Features.on("shroud"):
			vis = main.shroud.state_at(f["centre"])
		var i := info(f, vis)
		if not i["seen"]:
			continue
		if near_mode and not near_shown(f, i, main.selected):
			continue
		var wp: Vector3 = f["centre"] + Vector3(0.0, LIFT, 0.0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(G.lifted(wp))
		var a := 1.0 if i["live"] else 0.5
		if i["empty"]:
			_label(canvas, font, sp, "empty", Color(0.8, 0.8, 0.8, a))
			continue
		var col: Color = colour(i["frac"])
		col.a = a
		var x := sp.x - WIDTH * 0.5
		canvas.draw_rect(Rect2(x - 1.0, sp.y - 1.0, WIDTH + 2.0, 6.0), Color(0, 0, 0, 0.7 * a + 0.1))
		canvas.draw_rect(Rect2(x, sp.y, WIDTH * i["frac"], 4.0), col)
		for q in [0.25, 0.5, 0.75]:   # tick marks: a second cue that does not rely on colour
			canvas.draw_rect(Rect2(x + WIDTH * q - 0.5, sp.y, 1.0, 4.0), Color(0, 0, 0, 0.55))
		if cb:
			_label(canvas, font, sp + Vector2(0.0, 6.0), "%d%%" % int(round(i["frac"] * 100.0)), Color(1, 1, 1, a))


static func _label(canvas: Control, font: Font, at: Vector2, text: String, col: Color) -> void:
	preload("res://scripts/labels.gd").backed(canvas, font, at + Vector2(-float(text.length()) * 3.2, 11.0), text, 11, col)
