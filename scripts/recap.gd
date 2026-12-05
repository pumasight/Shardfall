# Shardfall - GPL-3.0-or-later
extends RefCounted
const Features = preload("res://scripts/features.gd")
## Game recap, slice 1 (Job change #88): a timeline of what happened and when, written at game end.
## It only RECORDS (no RNG draws, no effect on the sim), so determinism tests stay the same.
## Slice 1 records random events (#85), weather changes and the end of the game.
## Files go to user://recaps/ (the game cannot write into the job folder).

static var seed_label := ""   # the seed used for this game, or "random"
static var entries: Array = []  # {t: float, kind: String, who: String, text: String}
static var last_text := ""      # the markdown written at game end (shown by the recap panel)


## Called when a game starts (g.gd reset). Reads SHARDFALL_SEED if set; otherwise a random id.
## Uses no gameplay RNG, so the sim is unchanged.
static func reset() -> void:
	var env := OS.get_environment("SHARDFALL_SEED")
	seed_label = env if env != "" else "random-%d" % (Time.get_ticks_usec() % 1000000)
	entries = []


## Record one timeline entry. who = "you", "enemy" or "both".
static func note(kind: String, who: String, text: String) -> void:
	entries.append({"t": G.time, "kind": kind, "who": who, "text": text})


static func _clock(t: float) -> String:
	var s := int(t)
	return "%d:%02d" % [s / 60, s % 60]


## Plain-text recap as Markdown (the same text goes to the file and to test output).
static func markdown(result: String) -> String:
	var lines: PackedStringArray = []
	lines.append("# Shardfall recap")
	lines.append("")
	lines.append("- Seed: %s" % seed_label)
	lines.append("- Result: %s at %s" % [result, _clock(G.time)])
	lines.append("- Losses: you %d, enemy %d" % [G.lost[0], G.lost[1]])
	lines.append("")
	lines.append("## Timeline")
	if entries.is_empty():
		lines.append("- Nothing unusual happened.")
	for e in entries:
		lines.append("- %s [%s] %s (%s)" % [_clock(e.t), e.kind, e.text, e.who])
	lines.append("")
	lines.append("## Why it went this way")
	lines.append("- %s" % _why(result))
	return "\n".join(lines) + "\n" + G.Conscience.markdown_section() + officers_section()


## #93d: who was troubled by what, who left and why, and the bonds that stand out. "" when officers' conscience is off.
static func officers_section() -> String:
	if not G.OfficerScript.conscience_on():
		return ""
	var lines: PackedStringArray = ["", "## Officers"]
	for team in 2:
		var side := "You" if team == G.PLAYER else "Enemy"
		for sq in G.squads[team]:
			if sq.rec.is_empty() or not sq.rec.has("leaning"):
				continue
			var bits: PackedStringArray = [G.OfficerScript.leaning_line(sq.rec)]
			var tl: String = G.OfficerScript.troubled_line(sq.rec)
			if tl != "":
				bits.append(tl)
			var sl: String = G.OfficerScript.stage_line(sq.rec)
			if sl != "":
				bits.append(sl)
			var bl: String = G.Bonds.line(team, sq)
			if bl != "":
				bits.append(bl)
			if sq.hesitations > 0 or sq.refusals > 0:
				bits.append("hesitated %d, refused %d" % [sq.hesitations, sq.refusals])
			lines.append("- %s, %s (%s): %s" % [sq.officer, sq.name, side, "; ".join(bits)])
		var pc: Array = G.Bonds.pair_counts(team)
		lines.append("- %s bonds: %d close pairs, %d rival pairs" % [side, pc[0], pc[1]])
	var any := false
	for d in G.Defection.log:
		lines.append("- %s left (%s): %s, %s" % [d["officer"], "you" if d["team"] == G.PLAYER else "enemy", d["why"], d["how"]])
		any = true
	if not any:
		lines.append("- Nobody left.")
	return "\n".join(lines) + "\n"


## Rule-based one-liner: no AI call. Counts what the timeline shows.
static func _why(result: String) -> String:
	var events := 0
	var weather := 0
	for e in entries:
		if e.kind == "event":
			events += 1
		elif e.kind == "weather":
			weather += 1
	return "%s with %d random events and %d weather changes on the map." % [result, events, weather]


## Write the recap file and return its path ("" if the write failed or the recap feature is off).
static func export(result: String) -> String:
	if not Features.on("recap"):   # Job change #88 slice 4: feature switch off = no file
		return ""
	DirAccess.make_dir_recursive_absolute("user://recaps")
	var path := "user://recaps/recap-%s-%s.md" % [seed_label, Time.get_date_string_from_system()]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	last_text = markdown(result)
	f.store_string(last_text)
	return ProjectSettings.globalize_path(path)


## Slice 3 (Job change #88): on-screen recap panel. F11 toggles it, during play or after the end.
## The panel shows the same text as the file. Before the game ends it shows the timeline so far.
static func toggle_panel(host: Node) -> void:
	var old := host.get_node_or_null("RecapPanel")
	if old != null:
		host.remove_child(old)   # detach now so the name is free at once; free at frame end
		old.queue_free()
		return
	if not Features.on("recap"):   # slice 4: feature switch off = no panel
		return
	var text := last_text if last_text != "" else markdown("in progress")
	var panel := PanelContainer.new()
	panel.name = "RecapPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(520, 420)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var lbl := Label.new()
	lbl.name = "RecapText"
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(480, 0)
	scroll.add_child(lbl)
	var close := Button.new()
	close.text = "Close (F11)"
	close.tooltip_text = "Close this recap."
	close.pressed.connect(func(): panel.get_parent().remove_child(panel); panel.queue_free())
	box.add_child(close)
	host.add_child(panel)
