# Shardfall - GPL-3.0-or-later
## The COMMANDERS card (Tim 2026-12-24): every player squad by its commander's name, what it is doing, and
## standard orders. Orders go through G.issue on the commander, which moves the whole squad (and replays).
## Click a name to select the squad and look at it.
## One box per commander with its own colour stripe; only the chosen one (clicked here or on the map) is open.
extends VBoxContainer
const UnitScript = preload("res://scripts/unit.gd")
const Rank = preload("res://scripts/rank.gd")

var main          # main.gd: camera and selection
var hud_ref       # hud.gd: message()
var shown := false
var strip: VBoxContainer   # one button per commander, down the left edge (hud.gd places it)
var _tags := {}            # squad -> that button
var _hot := {}             # Alt+number -> order for the open commander
var open_sq = null       # the commander whose box is open
var _sel_sq = null       # squad of the map selection at the last look
const STRIPES := [Color(1.0, 0.82, 0.1), Color(0.3, 0.75, 1.0), Color(0.85, 0.5, 1.0), Color(1.0, 0.55, 0.25),
	Color(0.35, 0.9, 0.7), Color(1.0, 0.5, 0.65), Color(0.65, 0.8, 0.35), Color(0.75, 0.75, 0.8)]
var _rows := {}   # squad -> {"box", "name", "task"}
var _t := 0.0


func refresh(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.3
	var live: Array = G.squads[G.PLAYER].filter(func(q): return not q.living().is_empty())
	for q in _rows.keys():
		if not live.has(q):
			_rows[q]["box"].queue_free()
			_rows.erase(q)
			if _tags.has(q):
				_tags[q].queue_free()
				_tags.erase(q)
	var sel = null
	for u in main.selected:
		if is_instance_valid(u) and "squad" in u and u.squad != null and u.team == G.PLAYER:
			sel = u.squad
			break
	if sel != _sel_sq and sel != null:
		open_sq = sel
	_sel_sq = sel
	if not live.has(open_sq):
		open_sq = live[0] if not live.is_empty() else null
	for q in live:
		if not _rows.has(q):
			_rows[q] = _make_row(q)
		var who: String = q.officer if q.officer != "" else "No name yet"
		var is_open: bool = q == open_sq
		_rows[q]["box"].visible = is_open
		_rows[q]["task"].text = task_of(q)
		var s := strength_of(q)
		_rows[q]["name"].text = "%s %s \u2605 %s \u00b7 %s  %d/%d" % ["\u25be" if is_open else "\u25b8", key_of(q), who, q.name, s["foot"], G.Company.INFANTRY_CAP]
		var extra := ""
		if s["veh"] > 0:
			extra += "  Vehicles %d/%d" % [s["veh"], G.Company.MAX_VEHICLES]
		if s["med"] > 0:
			extra += "  Medics %d" % s["med"]
		_rows[q]["strength"].text = "Soldiers %d/%d%s  Health %d%%" % [s["foot"], G.Company.INFANTRY_CAP, extra, s["health"]]
		_rows[q]["ranks"].text = ranks_of(q)
		_rows[q]["strength"].visible = is_open
		_rows[q]["ranks"].visible = is_open and not _rows[q]["ranks"].text.ends_with("all recruits")
		_rows[q]["buttons"].visible = is_open
		_tag(q, who, s)
		var state: Array = UnitScript.lead_condition(s["lead"] / 100.0)
		var rank: String = Rank.name_of(q.leader) if Rank.on() and q.leader != null and is_instance_valid(q.leader) else "Commander"
		_rows[q]["cond"].text = "Rank: %s   Condition: %s (%d%%)" % [rank, state[0], s["lead"]] if is_open else state[0]
		if q.away != null and is_instance_valid(q.away):
			_rows[q]["cond"].text = "Away healing (%d%%). Acting: %s" % [roundi(100.0 * q.away.hp / q.away.max_hp), rank]
		_rows[q]["cond"].add_theme_color_override("font_color", Color(0.45, 0.95, 0.45) if state[0] == "OK" else state[1])
		var bar: ProgressBar = _rows[q]["bar"]
		bar.value = s["health"]
		var sup: float = G.Supply.of_squad(q) if G.Supply.on() else -1.0
		_rows[q]["supply"].visible = sup >= 0.0
		_rows[q]["supply"].text = "Supply %d%%" % roundi(sup)
		_rows[q]["supply"].add_theme_color_override("font_color", Color(1.0, 0.55, 0.3) if sup < G.Supply.LOW else Color(0.6, 0.8, 1.0))
		_rows[q]["fill"].bg_color = Color.from_hsv(clampf((s["health"] - 30.0) / 60.0, 0.0, 1.0) * 0.33, 0.8, 0.9)   # red at 30% or less, green at 90%
	shown = not live.is_empty()


## The number key that picks him: 1-9, then 0 for the tenth.
static func key_of(q) -> String:
	return str((G.squads[G.PLAYER].find(q) + 1) % 10)


## The commander's line in the edge strip: name, soldiers, and a word when something is wrong. Click = go there.
func _tag(q, who: String, s: Dictionary) -> void:
	if strip == null:
		return
	if not _tags.has(q):
		var b := _button(strip, "", func(): _look(q), "Go to this commander.")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 11)
		b.add_theme_color_override("font_color", STRIPES[maxi(0, G.squads[G.PLAYER].find(q)) % STRIPES.size()])
		_tags[q] = b
	var state: String = UnitScript.lead_condition(s["lead"] / 100.0)[0]
	var note := "healing" if q.healing else ("acting" if q.away != null else ("" if state == "OK" else state))
	if note == "" and G.Supply.on():
		note = G.Supply.word(q)
	_tags[q].text = "%s \u2605 %s  %d/%d%s" % [key_of(q), who, s["foot"], G.Company.INFANTRY_CAP, "  " + note if note != "" else ""]


## Alt+1..5: the orders, for the commander whose panel is open.
func hotkey(code: int) -> bool:
	var i := code - KEY_1
	if i < 0 or i > 4 or open_sq == null or not is_visible_in_tree():
		return false
	order(open_sq, ["patrol", "attack", "hold", "guard", "post"][i])
	return true


## Head count and health (all members together; "lead" is the commander's own), in percent.
static func strength_of(q) -> Dictionary:
	var list: Array = q.living()
	var out := {"foot": G.Company.foot(list), "veh": 0, "med": G.Company.counts(list)["med"], "health": 0, "lead": 0}
	var hp := 0.0
	var full := 0.0
	for u in list:
		out["veh"] += 1 if G.squad_class(u) == "vehicle" else 0
		hp += u.hp
		full += u.max_hp
	out["health"] = roundi(100.0 * hp / full) if full > 0.0 else 0
	if q.leader != null and is_instance_valid(q.leader):
		out["lead"] = roundi(100.0 * q.leader.hp / q.leader.max_hp)
	return out


## The ranked soldiers under the commander, highest first: "Ranks: 1 Sergeant, 2 Private".
static func ranks_of(q) -> String:
	var parts: Array = []
	for r in range(Rank.NAMES.size() - 1, 0, -1):
		var n := 0
		for u in q.living():
			n += 1 if u != q.leader and int(u.rank) == r else 0
		if n > 0:
			parts.append("%d %s" % [n, Rank.NAMES[r]])
	return "Ranks: " + (", ".join(parts) if not parts.is_empty() else "all recruits")


## One short line: what the squad is doing right now.
static func task_of(q) -> String:
	if q.healing:
		return "healing at base"
	if q.gathering:
		return "gathering: %s" % q.objective.get("label", "the squad")
	if q.on_post():
		return "on post (runs itself)"
	if not q.objective.is_empty():
		return str(q.objective.get("label", "on a job"))
	if q.role != "none":
		return q.role_name()
	if not q.sortie.is_empty():
		return "joining up" if q.sortie["stage"] == "rally" else "meeting the wave to the %s" % q.patrol_side
	if q.patrolling:
		return "patrolling the front" if q.patrol_side == "" else "patrolling the %s side" % q.patrol_side
	var lead = q.leader
	if lead == null:
		return ""
	if lead.order == "amove" or lead.order == "attack":
		return "attacking"
	if lead.order == "move":
		return "moving"
	return "holding" if q.holding else "waiting for orders"


func _make_row(q) -> Dictionary:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	var stripe: Color = STRIPES[maxi(0, G.squads[G.PLAYER].find(q)) % STRIPES.size()]
	style.bg_color = Color(0.13, 0.15, 0.19)
	style.border_color = stripe
	style.border_width_left = 5
	style.set_corner_radius_all(4)
	style.set_content_margin_all(5)
	style.content_margin_left = 10
	card.add_theme_stylebox_override("panel", style)
	add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	var head := _button(box, "", func(): _look(q), "Open this commander, select the squad and look at it.")
	head.flat = true
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.clip_text = true
	head.add_theme_color_override("font_color", stripe)
	var task := Label.new()
	task.add_theme_font_size_override("font_size", 13)
	task.add_theme_color_override("font_color", Color(0.7, 0.75, 0.82))
	task.clip_text = true
	task.custom_minimum_size = Vector2(215, 0)
	box.add_child(task)
	var cond := Label.new()
	cond.add_theme_font_size_override("font_size", 13)
	cond.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cond.custom_minimum_size = Vector2(215, 0)
	box.add_child(cond)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(215, 7)
	var fill := StyleBoxFlat.new()
	bar.add_theme_stylebox_override("fill", fill)
	box.add_child(bar)
	var supply := Label.new()
	supply.add_theme_font_size_override("font_size", 12)
	box.add_child(supply)
	var ranks := Label.new()
	ranks.add_theme_font_size_override("font_size", 12)
	ranks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ranks.custom_minimum_size = Vector2(215, 0)
	box.add_child(ranks)
	var strength := Label.new()
	strength.add_theme_font_size_override("font_size", 12)
	strength.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strength.custom_minimum_size = Vector2(215, 0)
	box.add_child(strength)
	var hint := Label.new()
	hint.text = "Alt+number gives the order"
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	box.add_child(hint)
	var row := GridContainer.new()
	row.columns = 2
	box.add_child(row)
	_button(row, "1  Patrol front", func(): order(q, "patrol"), "Sweep back and forth across the side of your base that faces the enemy, fighting what turns up.")
	_button(row, "2  Attack nearest", func(): order(q, "attack"), "Attack-move on the nearest enemy your side can see.")
	_button(row, "3  Hold here", func(): order(q, "hold"), "Stay where the squad is now.")
	_button(row, "4  Guard harvester", func(): order(q, "guard"), "Escort the nearest harvester.")
	_button(row, "5  Send to a spot", func(): order(q, "post"), "Then click where they should stay. Click one of your buildings to garrison it.")
	return {"box": card, "name": head, "task": task, "cond": cond, "ranks": ranks, "strength": strength, "bar": bar, "supply": supply, "fill": fill, "buttons": row}


func _button(parent: Node, text: String, action: Callable, tip: String) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE   # so Space still pauses the game
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _look(q) -> void:
	if q.living().is_empty():
		return
	open_sq = q
	_t = 0.0
	_look_select(q)
	# Tim 2026-12-24: go to the officer himself and mark him, on the map and the mini map.
	var lead = q.leader
	if lead == null or not is_instance_valid(lead):
		main.cam.position = main.CamNav.centre_of(q.living())
		return
	main.cam.position = lead.position
	hud_ref.ping_minimap(lead.position)
	if G.fx != null:
		G.fx.marker(lead.position, Color(1.0, 0.85, 0.2))


func _look_select(q) -> void:
	main._clear_sel()
	for u in q.living():
		main._add_sel(u)


## Returns true when the order was given.
func order(q, what: String) -> bool:
	if q.living().is_empty() or q.leader == null:
		return false
	var lead = q.leader
	var c: Vector3 = q._centre()
	var who: String = q.officer if q.officer != "" else q.name
	match what:
		"post":
			_look_select(q)   # his men stay selected, the camera stays where the player is looking
			main.start_post(q)
			_t = 0.0
			return true
		"patrol":
			var hq = G.nearest_building(G.PLAYER, "hq", c)
			if hq == null:
				return _fail("No Command Center to patrol.")
			var foe_hq = G.nearest_building(G.ENEMY, "", hq.position)
			var dir: Vector3 = foe_hq.position - hq.position if foe_hq != null else Vector3.FORWARD
			q.patrol_ring = q.free_patrol_ring()
			G.issue(G.PLAYER, {"type": "patrol", "units": [lead], "points": G.SquadScript.patrol_arc_points(hq.position, dir, q.patrol_ring), "loop": false})
		"attack":
			var foe = G.find_enemy(G.PLAYER, c, 4000.0, true)
			if foe == null:
				return _fail("%s: no enemy in sight." % who)
			G.issue(G.PLAYER, {"type": "amove", "units": [lead], "pos": foe.position})
		"hold":
			G.issue(G.PLAYER, {"type": "squad_hold", "units": [lead]})
		"guard":
			var near = null
			for h in G.units_of(G.PLAYER, "harvester"):
				if h.alive and (near == null or c.distance_to(h.position) < c.distance_to(near.position)):
					near = h
			if near == null:
				return _fail("No harvester to guard.")
			G.issue(G.PLAYER, {"type": "guard", "units": [lead], "target": near})
	hud_ref.message("%s: ordered." % who, Color(0.6, 0.9, 1.0))
	_t = 0.0
	return true


func _fail(why: String) -> bool:
	hud_ref.message(why, Color(1.0, 0.7, 0.4))
	return false
