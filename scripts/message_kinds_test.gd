# Shardfall - GPL-3.0-or-later
## SHARDFALL_TEST=messagekinds (#154): every literal message in the scripts has a kind, the legend exists, the filter
## hides and shows lines, the colour-blind ramp differs by brightness and symbol, colours off restores plain lines.
extends Node

const MK = preload("res://scripts/message_kinds.gd")
const SKIP_FILES := ["message_kinds_test.gd", "voice_test.gd", "panel_dock_test.gd", "layout_overlap_test.gd", "panel_fuzz_test.gd", "capture_test.gd", "flash_test.gd"]


static var started := false


func run(_m) -> void:
	if started:
		return
	started = true
	await get_tree().process_frame
	var problems: Array = []
	# 1. every literal message maps to a row
	var re := RegEx.new()
	re.compile("(?:message|alert|log_line)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var unmapped: Array = []
	var n := 0
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd") or f in SKIP_FILES:
			continue
		var src := FileAccess.get_file_as_string("res://scripts/" + f)
		for m in re.search_all(src):
			var t: String = m.get_string(1).replace("\\n", " ").replace("\\\"", "\"")
			var letters := RegEx.new()
			letters.compile("[A-Za-z]{3}")
			if letters.search(t.replace("%s", "").replace("%d", "")) == null:
				continue   # only placeholders: the text is made at run time
			if t in ["one", "two", "three", "test alert", "test alert 2", "Old style notice."] or t.begins_with("LOG-TEST") or t.begins_with("FILL") or t.begins_with("HINT-TEST"):
				continue
			n += 1
			if MK.kind_of(t) == "":
				unmapped.append("%s: %s" % [f, t.left(60)])
	if not unmapped.is_empty():
		problems.append("%d unmapped messages, first: %s" % [unmapped.size(), unmapped[0]])
		for u in unmapped:
			print("messagekinds: unmapped ", u)
	# 2. table sanity + legend
	for id in MK.KINDS:
		var row: Array = MK.KINDS[id]
		if int(row[0]) < 1 or int(row[0]) > 5 or not (row[1] in MK.CATEGORIES):
			problems.append("bad row " + id)
	if MK.LEGEND.size() != 5 or MK.legend_text().length() < 50 or MK.legend_short() == "":
		problems.append("legend text missing")
	# 3. colour-blind ramp: 1, 2, 3 differ in brightness and 1-2 carry a symbol and a bar
	var l1 := MK.bar_colour(1, true).get_luminance()
	var l2 := MK.bar_colour(2, true).get_luminance()
	var l3 := MK.bar_colour(3, true).get_luminance()
	if not (l1 > l2 + 0.1 and l3 > l2 + 0.1 and l1 != l3) or MK.symbol(1) == MK.symbol(2) or MK.bar_width(1) <= MK.bar_width(2) or MK.bar_width(3) != 0:
		problems.append("colour-blind ramp not distinct")
	if MK.bar_colour(1, false).is_equal_approx(MK.bar_colour(2, false)):
		problems.append("normal ramp not distinct")
	# 4. the card: filter, colours off
	var h = G.hud
	h.old_places = false
	for c in h.log_box.get_children():
		h.log_box.remove_child(c)
		c.free()
	h.set_msg_filter(5, "", false)
	h.message("Our base is under attack!", Color.WHITE)         # 1 combat
	h.alert("Enemy attack wave 2 incoming from the north!", Color.WHITE)   # 2 combat
	h.message("Quartermaster: queued a Tank.", Color.WHITE)       # 3 staff
	h.message("Hold ground on", Color.WHITE)                      # 4 orders
	h.message("Press F1 for help", Color.WHITE)                   # 5 system
	var kids: Array = h.log_box.get_children()
	var imps: Array = []
	for k in kids:
		imps.append(k.get_meta("imp"))
	if imps != [5, 4, 3, 2, 1]:
		problems.append("importance %s" % str(imps))
	if kids.size() == 5:
		if not (kids[4].text.contains("!! ") and kids[3].text.contains("! ") and not kids[2].text.contains("!")):
			problems.append("symbols missing")
		var sb: StyleBoxFlat = kids[4].get_theme_stylebox("normal")
		if sb.border_width_left != 6:
			problems.append("no bar on critical")
		if kids[4].get_theme_font("font") == kids[2].get_theme_font("font"):
			problems.append("critical not bold")
	h.set_msg_filter(2, "", false)
	var vis := 0
	for k in h.log_box.get_children():
		vis += 1 if k.visible else 0
	if vis != 2:
		problems.append("important-only shows %d, want 2" % vis)
	h.set_msg_filter(5, "staff", false)
	vis = 0
	for k in h.log_box.get_children():
		vis += 1 if k.visible else 0
	if vis != 1:
		problems.append("category staff shows %d, want 1" % vis)
	h.set_msg_filter(5, "", false)
	vis = 0
	for k in h.log_box.get_children():
		vis += 1 if k.visible else 0
	if vis != 5:
		problems.append("all shows %d, want 5" % vis)
	# remembered
	MK.set_filter(2, "intel")
	if MK.filter_max() != 2 or MK.filter_cat() != "intel":
		problems.append("filter not remembered")
	MK.set_filter(5, "")
	# colours off: plain text, no bar, no symbol
	MK.set_colours(false)
	h.refresh_msg_colours()
	var k0: Label = h.log_box.get_child(h.log_box.get_child_count() - 1)
	if k0.text.contains("!!") or k0.get_theme_stylebox("normal").border_width_left != 0:
		problems.append("colours off still styled")
	MK.set_colours(true)
	h.refresh_msg_colours()
	# legend opens
	h.toggle_msg_legend()
	if h.msg_legend == null or not h.msg_legend.visible:
		problems.append("legend did not open")
	h.toggle_msg_legend()
	print("messagekinds: %d literal messages checked, %d unmapped" % [n, unmapped.size()])
	for p in problems:
		print("messagekinds: PROBLEM ", p)
	print("messagekinds: PASS" if problems.is_empty() else "messagekinds: FAIL")
	get_tree().quit()
