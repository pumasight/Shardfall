# Shardfall - GPL-3.0-or-later
## SHARDFALL_TEST=voice (#153): every message kind has a recorded line, files load, the Quiet - Noisy slider filters,
## lines never overlap, a click plays at level 0, repeats are limited, sim state is untouched.
extends Node

const VL = preload("res://scripts/voice_lines.gd")
const MK = preload("res://scripts/message_kinds.gd")
static var started := false


func run(m) -> void:
	if started:
		return
	started = true
	await get_tree().process_frame
	await get_tree().process_frame
	var Vo = preload("res://scripts/voice.gd")
	var v = G.voice
	var bad: Array = []
	var d: Dictionary = G.Features.load_state().duplicate(true)
	# 1. table covers every kind; every row points at a real kind; files exist and load
	for kind in MK.KINDS:
		var found := false
		for lid in VL.LINES:
			if VL.LINES[lid][1] == kind:
				found = true
		if not found:
			bad.append("kind %s has no voice line" % kind)
	var total := 0
	var nfiles := 0
	for lid in VL.LINES:
		var row: Array = VL.LINES[lid]
		if not MK.KINDS.has(row[1]):
			bad.append("line %s has unknown kind %s" % [lid, row[1]])
		var paths: Array = []
		if row[2] == "officer":
			for i in VL.OFFICER_POOL.size():
				paths.append("res://assets/voice/officer%d/%s.ogg" % [i, lid])
		else:
			paths.append("res://assets/voice/%s/%s.ogg" % [row[2], lid])
		for p in paths:
			nfiles += 1
			if not ResourceLoader.exists(p) or load(p) == null:
				bad.append("missing or unloadable " + p)
			else:
				total += FileAccess.get_file_as_bytes(p).size()
		if String(row[0]).split(" ").size() > 12:
			bad.append("line too long: " + lid)
	if total > 10 * 1024 * 1024:
		bad.append("voice files over 10 MB: %d" % total)
	# 2. line choice
	if VL.line_for("Base under attack at the crystal field!") != "base_attacked__operations":
		bad.append("base attack line: " + VL.line_for("Base under attack at the crystal field!"))
	if VL.line_for("Objective failed") != "objective__fail":
		bad.append("objective fail line")
	if VL.line_for("zzzz qqqq") != "":
		bad.append("unknown text should have no line")
	# 3. slider filter (importance <= level)
	Vo.set_on(true)
	var exp := {0: [false, false, false], 1: [true, false, false], 2: [true, true, false], 3: [true, true, true]}
	for lvl in exp:
		Vo.set_level(lvl)
		var got := [Vo.allowed(1), Vo.allowed(2), Vo.allowed(3)]
		if got != exp[lvl]:
			bad.append("level %d allowed %s want %s" % [lvl, str(got), str(exp[lvl])])
	Vo.set_on(true)
	Vo.set_level(5)
	G.paused = false
	if not Vo.allowed(5):
		bad.append("level 5 should allow chatter")
	Vo.set_on(false)
	if Vo.allowed(1):
		bad.append("off should allow nothing")
	Vo.set_on(true)
	# Tim 2026-12-30: promotions and commander news are not spoken, not even at level 5; a click still plays them
	v.played.clear()
	v.on_message("A trooper was promoted to Sergeant.")
	if not v.played.is_empty() or not v.queue.is_empty() or v.now_playing != "":
		bad.append("a promotion was spoken")
	# 4. events: level 2 speaks important, not routine; click speaks anything
	Vo.set_level(2)
	v.played.clear()
	v._last_t.clear()
	v.on_message("Enemy attack wave incoming from the north")
	v.on_message("Production complete, tank ready")
	if v.played.size() != 1 or not String(v.played[0]).begins_with("wave_warning"):
		bad.append("level 2 played " + str(v.played))
	# overlap: while one speaks the next waits in the queue, never two at once
	v.on_message("Squad Alpha is in contact")
	if v.now_playing != v.played[0] or v.queue.size() != 1:
		bad.append("overlap: now=%s queue=%d" % [v.now_playing, v.queue.size()])
	# repeat limit
	v.on_message("Squad Alpha is in contact")
	if v.queue.size() != 1:
		bad.append("same line queued twice")
	# queue drains one at a time
	var before: int = v.played.size()
	for i in 1200:
		await get_tree().process_frame
		if v.queue.is_empty() and v.now_playing == "":
			break
	if v.played.size() != before + 1:
		bad.append("queued line did not play once: %d -> %d" % [before, v.played.size()])
	# paused: nothing starts
	v.played.clear()
	v._last_t.clear()
	v.now_playing = ""
	G.paused = true
	v.on_message("Base under attack!")
	G.paused = false
	if not v.played.is_empty():
		bad.append("played while paused")
	# click at level 0 and with the switch off
	Vo.set_level(0)
	Vo.set_on(false)
	v.played.clear()
	if not v.play_clicked("Production complete, tank ready", "") or v.played.size() != 1:
		bad.append("click did not play at level 0")
	if v.play_clicked("zzzz qqqq", ""):
		bad.append("click on a line without a voice returned true")
	# 5. message card: tooltips and click path
	var h = G.hud
	h.log_line("Production complete, tank ready")
	var l: Label = h.log_box.get_child(0)
	if l.tooltip_text != "Click to hear it" or l.mouse_filter != Control.MOUSE_FILTER_PASS:
		bad.append("message label not clickable: '%s'" % l.tooltip_text)
	v.played.clear()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	l.gui_input.emit(ev)
	if v.played.size() != 1:
		bad.append("label click did not play")
	h.log_line("zzzz qqqq")
	if h.log_box.get_child(0).tooltip_text != "No voice for this line":
		bad.append("no-voice tooltip missing")
	# 6. voices are deterministic from the officer number + trait (no RNG)
	if VL.officer_voice(3, "Bold") != VL.officer_voice(3, "Bold") or VL.path_for("report__officer", 2, "Bold") == "":
		bad.append("officer voice path")
	# 7. #165: a hidden (filtered) message is never spoken; every message literal in the scripts only gets a
	# loss/contact line when its words really say so.
	v.played.clear()
	v._last_t.clear()
	v.queue.clear()
	v.now_playing = ""
	Vo.set_on(true)
	Vo.set_level(5)
	G.paused = false
	v.on_message("Base under attack at the north gate!", "base_attacked", false)
	if not v.played.is_empty():
		bad.append("spoke a line the log hides")
	v.on_message("Base under attack at the north gate!", "base_attacked", true)
	if v.played.size() != 1:
		bad.append("did not speak a visible line")
	h.set_msg_filter(5, "intel", false)
	v.played.clear()
	v._last_t.clear()
	v.now_playing = ""
	v.queue.clear()
	h.message("Our base is under attack!", Color.WHITE)   # combat: hidden by the Intel filter
	if not v.played.is_empty():
		bad.append("spoke a combat line while the log filter hides combat")
	h.set_msg_filter(5, "", false)
	var re := RegEx.new()
	re.compile("(?:message|alert|log_line)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var checked := 0
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd") or f.ends_with("_test.gd"):
			continue
		var src := FileAccess.get_file_as_string("res://scripts/" + f)
		for mt in re.search_all(src):
			var t: String = mt.get_string(1).replace("\\n", " ").replace("%s", "Barracks").replace("%d", "3")
			var low := t.to_lower()
			var lid := VL.line_for(t)
			checked += 1
			if lid.begins_with("building_lost") and not (low.contains("destroyed") or low.contains("breaking")):
				bad.append("loss line for non-loss message: " + t.left(50))
			if lid.begins_with("building_lost") and low.begins_with("enemy"):
				bad.append("loss line for an enemy loss: " + t.left(50))
			if lid.begins_with("support_request"):
				var ok := false
				for k in ["request", "outnumbered", "counter-attacking", "pulling back", "is in contact", "surrendered", "hesitates", "refuse", "about to lose our post"]:
					if low.contains(k):
						ok = true
				if not ok:
					bad.append("support line for non-support message: " + t.left(50))
	if checked < 100:
		bad.append("message scan found only %d literals" % checked)
	G.Features.save_state(d)
	print("VOICE %s lines=%d files=%d bytes=%d %s" % ["PASS" if bad.is_empty() else "FAIL", VL.LINES.size(), nfiles, total, str(bad)])
	get_tree().quit(0 if bad.is_empty() else 1)
