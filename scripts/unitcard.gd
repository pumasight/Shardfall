# Shardfall - GPL-3.0-or-later
## Job change #198 (stage A of docs/design/CARDS-AND-UPGRADES.md): the UNIT card. Display only, no sim state.
## `text_for(selected)` builds the card text from existing state (rank.gd, morale.gd, squad.gd, orders_list.gd).
## The card body (a Label) is refreshed by hud.gd at 4 Hz, only while the selection is not empty.
extends VBoxContainer

var main   # main.gd
var shown := false
var _lbl: Label
var _t := 0.0
var _sig := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(230, 0)
	_lbl = Label.new()
	_lbl.add_theme_font_size_override("font_size", 12)
	_lbl.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95))
	_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl.custom_minimum_size = Vector2(220, 0)
	add_child(_lbl)


## Called every frame by hud.gd; rebuilds the text 4 times a second and only when it changed.
func refresh(delta: float) -> void:
	var sel: Array = main.selected.filter(func(e): return is_instance_valid(e) and e.get("team") == G.PLAYER and G.UNITS.has(e.kind))
	shown = not sel.is_empty()
	if not shown:
		_sig = ""
		return
	_t -= delta
	if _t > 0.0 and _sig != "":
		return
	_t = 0.25
	var s := text_for(sel)
	if s != _sig:
		_sig = s
		_lbl.text = s


## The card text for a list of player units. One unit: its own card. Several: a summary plus one row per class.
static func text_for(sel: Array) -> String:
	if sel.is_empty():
		return ""
	if sel.size() == 1:
		return _one(sel[0])
	var by: Dictionary = {}
	var hp := 0.0
	var mx := 0.0
	for u in sel:
		by[u.kind] = by.get(u.kind, 0) + 1
		hp += u.hp
		mx += u.max_hp
	var out: Array = ["%d units, health %d%%" % [sel.size(), int(100.0 * hp / maxf(mx, 1.0))]]
	var sq = sel[0].squad
	if sq != null and sel.all(func(u): return u.squad == sq):
		out.append(_officer_line(sq))
	for k in by.keys():
		out.append("  %d x %s" % [by[k], G.UNITS[k]["name"]])
	out.append("Morale: %s" % G.Morale.word(G.PLAYER))
	return "\n".join(out)


static func _one(u) -> String:
	var d: Dictionary = G.UNITS[u.kind]
	var out: Array = ["%s   HP %d/%d" % [d["name"], int(u.hp), int(u.max_hp)]]
	var r: String = G.Rank.line(u)
	if r != "":
		out.append(r)
	out.append("Morale: %s" % G.Morale.word(u.team))
	out.append("Role: " + String(d.get("hint", "")))
	if u.squad != null:
		out.append(_officer_line(u.squad, u == u.squad.leader))
		out.append("Reserves: %s" % (u.squad.last_decision if u.squad.last_decision != "" else "none asked for"))
	out.append("Orders: " + _orders(u))
	return "\n".join(out)


static func _officer_line(sq, is_leader := false) -> String:
	var traits: Array = sq.rec.get("traits", [])
	var s := "Squad %s, officer %s" % [sq.name, sq.officer if sq.officer != "" else "-"]
	if not traits.is_empty():
		s += " (%s)" % ", ".join(traits)
	if is_leader:
		s += " - leads it"
	return s


static func _orders(u) -> String:
	if u.retreating:
		return "Retreating"
	if u.plan.is_empty():
		return "no posts"
	var e: Dictionary = u.plan[mini(u.plan_i, u.plan.size() - 1)]
	return "%s (post %d of %d)" % [G.OrdersList.LABELS.get(e["k"], e["k"]), u.plan_i + 1, u.plan.size()]
