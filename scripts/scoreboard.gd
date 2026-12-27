# Shardfall - GPL-3.0-or-later
extends RefCounted
## Scoreboard after each level (Job change #54). Pure data + a plain Control panel; no secret maths.
##
## SCORE FORMULA (all of it, in one place):
##   score = 1000 if victory, else 0
##         + 10 per enemy thing destroyed (units and buildings)
##         - 5 per unit you lost, - 15 per building you lost
##         + credits earned / 10
##         + on victory: 0.5 per second you finished under the level's par time
##   (never below 0). Stars: Victory = 1, score >= STAR2 = 2, score >= STAR3 = 3. Defeat = 0 stars.
## Best score and best (fastest winning) time per level are saved in scores.json next to features.json.

const Features = preload("res://scripts/features.gd")
const MapChoice = preload("res://scripts/map_choice.gd")
const STAR2 := 1500
const STAR3 := 2200
const DEFAULT_PAR_MIN := 10


## Job change #105 step 3: Time and Score count up from 0 over this many seconds on the result page.
const COUNT_UP_SECS := 1.5


static func new_stats() -> Dictionary:
	var s := {}
	for k in ["units_built", "units_lost", "bldgs_built", "bldgs_lost"]:
		s[k] = [0, 0]
	return s


## Everything the board shows, taken from the finished game. `level` is the level dict ({} = skirmish).
static func collect(g, win: bool, level: Dictionary) -> Dictionary:
	var st: Dictionary = g.stats
	var side := []
	for t in 2:
		var o := 1 - t
		side.append({
			"units_built": st["units_built"][t], "units_lost": st["units_lost"][t],
			"bldgs_built": st["bldgs_built"][t], "bldgs_lost": st["bldgs_lost"][t],
			"kills": st["units_lost"][o] + st["bldgs_lost"][o],
			"earned": g.earned[t], "credits_left": g.money[t],
		})
	var par: float = float(level.get("par_minutes", DEFAULT_PAR_MIN)) * 60.0
	var score := 0.0
	if win:
		score += 1000.0 + maxf(0.0, par - g.time) * 0.5
	var me: Dictionary = side[0]
	score += 10.0 * me["kills"] - 5.0 * me["units_lost"] - 15.0 * me["bldgs_lost"] + me["earned"] / 10.0
	score = maxf(0.0, score)
	var stars := 0
	if win:
		stars = 3 if score >= STAR3 else (2 if score >= STAR2 else 1)
	var total: int = g.lost[0] + g.lost[1]
	var feats := []
	for id in Features.REGISTRY:
		var used: int = g.feat_used.get(id, 0)
		var caused: int = g.feat_loss.get(id, 0)
		if used == 0 and caused == 0:
			continue
		var v := Features.verdict({"used": used, "loss_caused": caused, "loss_total": total})
		feats.append({"id": id, "name": Features.REGISTRY[id]["name"], "used": used, "caused": caused,
			"verdict": v["v"], "why": v["why"], "state": Features.state_of(id)})
	var record := ""
	if G.Conscience.enabled():
		record = G.Conscience.live_line(0)
		if int(level.get("id", 0)) > 0:
			record += "\n" + G.Conscience.campaign_line()
	var advice: Array = preload("res://scripts/drills.gd").advice(win, level, g.time)   # #182: drills only
	return {"advice": advice, "grades": G.OfficerGrades.rows() if G.OfficerGrades.on() else [], "win": win, "record": record, "level_id": int(level.get("id", 0)), "level_name": str(level.get("name", "Skirmish")) + (" (custom map)" if MapChoice.is_custom() else ""),
		"custom_map": MapChoice.is_custom(), "map_kind": MapChoice.kind(false) if MapChoice.is_custom() else "",
		"time": g.time, "par": par, "score": int(score), "stars": stars, "side": side, "features": feats,
		"new_best_score": false, "new_best_time": false}


## Saves best score / best winning time; sets the "new best" flags in d (true only if better than before).
static func save_best(d: Dictionary) -> void:
	var path: String = Features.dir + "scores.json"
	var all: Dictionary = Features._read(path, {})
	var key := str(d["level_id"])
	if bool(d.get("custom_map", false)):   # #149: records on a changed map are kept apart
		key += "@" + str(d.get("map_kind", "custom"))
	var old: Dictionary = all.get(key, {})
	if not old.has("score") or d["score"] > old["score"]:
		d["new_best_score"] = old.has("score")   # a first-ever score is not announced as "new best"
		old["score"] = d["score"]
	if d["win"] and (not old.has("time") or d["time"] < old["time"]):
		d["new_best_time"] = old.has("time")
		old["time"] = d["time"]
	all[key] = old
	Features._write(path, all)


## Keep/Add/Drop in one click: Add = Force on, Keep = Auto (steward decides), Drop = Force off. Applies next game.
static func choose(id: String, choice: String) -> void:
	Features.set_state(id, {"add": "on", "keep": "auto", "drop": "off"}.get(choice, "auto"))


static func _mmss(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


## Plain-text version (used by the lab, the test and as the panel's body text).
## prog = 0..1 is the count-up progress (the result page animates it); 1.0 is the final text.
## Stars row, e.g. "**-  2 of 3 stars" (filled = *, empty = -).
static func star_line(d: Dictionary) -> String:
	var n := clampi(int(d["stars"]), 0, 3)
	return "Stars: %s%s   %d of 3 stars" % ["*".repeat(n), "-".repeat(3 - n), n]


## One-line comment for the star count (text only, no sound or numbers).
static func star_comment(stars: int) -> String:
	match clampi(stars, 0, 3):
		3: return "Flawless."
		2: return "Solid."
		1: return "Held on."
	return "Lost the field."


static func text(d: Dictionary, prog: float = 1.0) -> String:
	var L := []
	L.append("%s - %s (%s)" % ["VICTORY" if d["win"] else "DEFEAT", d["level_name"], "*".repeat(d["stars"]) if d["stars"] > 0 else "no stars"])
	var best := ""
	if prog >= 1.0 and d["new_best_score"]:
		best += "  NEW BEST SCORE"
	if prog >= 1.0 and d["new_best_time"]:
		best += "  NEW BEST TIME"
	L.append("Time %s (par %s)   Score %d%s" % [_mmss(d["time"] * prog), _mmss(d["par"]), int(d["score"] * prog), best])
	L.append("%-18s %8s %8s" % ["", "You", "Enemy"])
	var rows := [["Units built", "units_built"], ["Units lost", "units_lost"], ["Buildings built", "bldgs_built"],
		["Buildings lost", "bldgs_lost"], ["Destroyed", "kills"], ["Credits earned", "earned"], ["Credits left", "credits_left"]]
	for r in rows:
		L.append("%-18s %8d %8d" % [r[0], d["side"][0][r[1]], d["side"][1][r[1]]])
	for a in d.get("advice", []):
		L.append(str(a))
	if str(d.get("record", "")) != "":
		L.append(str(d["record"]))
	if d.has("roll"):
		L.append(str(d["roll"]))
	if d["features"].is_empty():
		L.append("Features: none were used this game.")
	for f in d["features"]:
		L.append("%s: used %d, caused %d enemy losses. Numbers suggest: %s (%s). Now: %s" % [f["name"], f["used"], f["caused"], f["verdict"], f["why"], f["state"]])
	return "\n".join(L)


## Builds the screen. callbacks = {"continue": Callable, "replay": Callable, "menu": Callable, "features": Callable (optional)}.
static func build_panel(d: Dictionary, callbacks: Dictionary) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.95)
	sb.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	var head := Label.new()
	head.text = text(d, 0.0)   # count-up starts at zero (#105 step 3)
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if d["win"] else Color(1.0, 0.5, 0.45))
	box.add_child(head)
	# Job change #105 step 6: stars row and one-line comment under the score.
	var stars := Label.new()
	stars.text = star_line(d)
	stars.add_theme_font_size_override("font_size", 14)
	box.add_child(stars)
	p.set_meta("stars_label", stars)
	# Job change #156 area 6: the stars pop in after the count-up (Game feel Off = shown at once).
	var fs: float = Features.feel_scale()
	if fs > 0.0 and d["stars"] > 0:
		stars.modulate.a = 0.0
		stars.pivot_offset = Vector2(40, 8)
		var st := p.create_tween()
		st.tween_interval(COUNT_UP_SECS * 0.8)
		st.tween_property(stars, "modulate:a", 1.0, 0.15)
		st.parallel().tween_property(stars, "scale", Vector2.ONE * (1.0 + 0.3 * fs), 0.15)
		st.tween_property(stars, "scale", Vector2.ONE, 0.2)
	var comment := Label.new()
	comment.text = star_comment(int(d["stars"]))
	comment.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	box.add_child(comment)
	# Job change #156 area 6: small "who was ahead" graph (battle card history, -1..1), if there is one.
	var pts: Array = d.get("graph", [])
	if pts.size() >= 2:
		var gr := Control.new()
		gr.custom_minimum_size = Vector2(0, 56)
		gr.tooltip_text = "How the battle looked over time: above the line you were ahead, below it the enemy was."
		gr.draw.connect(func():
			var w := gr.size.x
			var h := gr.size.y
			gr.draw_rect(Rect2(0, 0, w, h), Color(0.1, 0.12, 0.16))
			gr.draw_line(Vector2(0, h * 0.5), Vector2(w, h * 0.5), Color(0.4, 0.45, 0.5), 1.0)
			var t0: float = float(pts[0][0])
			var span: float = maxf(1.0, float(pts[pts.size() - 1][0]) - t0)
			var prev := Vector2.ZERO
			for i in pts.size():
				var v := Vector2((float(pts[i][0]) - t0) / span * w, h * 0.5 - clampf(float(pts[i][1]), -1.0, 1.0) * h * 0.45)
				if i > 0:
					gr.draw_line(prev, v, Color(0.5, 1.0, 0.6) if float(pts[i][1]) >= 0.0 else Color(1.0, 0.5, 0.45), 2.0)
				prev = v)
		box.add_child(gr)
	var tw := p.create_tween()
	tw.tween_method(func(k: float): head.text = text(d, k), 0.0, 1.0, COUNT_UP_SECS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	p.set_meta("countup", tw)   # the test steps it; the game lets it run
	if not d.get("grades", []).is_empty():
		box.add_child(G.OfficerGrades.build(d))
	if not d["features"].is_empty():
		var t := Label.new()
		t.text = "Adjust features for the next level (Add = force on, Keep = steward decides, Drop = force off):"
		box.add_child(t)
	for f in d["features"]:
		var row := HBoxContainer.new()
		var nm := Label.new()
		nm.text = "%s  [%s]" % [f["name"], f["verdict"]]
		nm.custom_minimum_size.x = 300
		row.add_child(nm)
		for c in ["add", "keep", "drop"]:
			var b := Button.new()
			b.text = c.capitalize()
			b.tooltip_text = "Decide what happens to this feature: add it, keep it as is, or drop it."
			b.pressed.connect(func(): choose(f["id"], c); nm.text = "%s  -> %s" % [f["name"], c])
			row.add_child(b)
		box.add_child(row)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	for pair in [["Continue", "continue"], ["Replay", "replay"], ["Menu", "menu"]]:
		var b := Button.new()
		b.text = pair[0]
		if pair[1] == "continue" and bool(callbacks.get("next_ok", false)):
			b.text = "Next mission"   # Job change #156 area 6: say what Continue does
		b.tooltip_text = {"continue": "Start the next mission." if b.text == "Next mission" else "Keep playing.", "replay": "Watch this game again.", "menu": "Back to the menu."}.get(pair[1], "")
		if callbacks.has(pair[1]):
			b.pressed.connect(callbacks[pair[1]])
		_dress(b, pair[1] == "continue")
		bar.add_child(b)
	box.add_child(bar)
	return p


## Tim 2026-12-24: the way on was plain text he did not see. The first button is big and orange, the others boxed.
static func _dress(b: Button, primary: bool) -> void:
	b.custom_minimum_size = Vector2(300 if primary else 110, 60 if primary else 48)
	b.add_theme_font_size_override("font_size", 28 if primary else 15)
	if primary:   # dark text on bright amber: nothing else on the panel looks like it
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color(0.08, 0.06, 0.02))
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		var fill := Color(1.0, 0.72, 0.1) if primary else Color(0.15, 0.17, 0.21)
		box.bg_color = fill.lightened(0.18) if state == "hover" else (fill.darkened(0.2) if state == "pressed" else fill)
		box.border_color = Color(1.0, 0.95, 0.7) if primary else Color(0.4, 0.45, 0.55)
		box.set_border_width_all(2)
		box.set_corner_radius_all(4)
		b.add_theme_stylebox_override(state, box)
