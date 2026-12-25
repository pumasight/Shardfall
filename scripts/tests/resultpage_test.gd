# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=resultpage. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=scoreboard (Job change #54): fake finished games in a scratch folder.
## SHARDFALL_TEST=resultpage (#105 steps 1-3): the level result screen lives in the right panel, not over the map; Time/Score count up.
func tick(_delta: float) -> void:
	var problems: Array = []
	var S = G.Scoreboard
	var lvl := {"id": 2, "name": "Keep the Lights On", "par_minutes": 8}
	G.stats = S.new_stats()
	G.time = 300.0
	G.lost = [1, 2]
	G.earned = [900, 100]
	var d: Dictionary = S.collect(G, true, lvl)
	d["level_id"] = 2
	main.hud.show_scoreboard(d)
	if not main.hud.result_page.visible:
		problems.append("result page not shown")
	if main.hud.result_page.get_node_or_null("Scoreboard") == null:
		problems.append("no scoreboard panel in the page")
	if main.hud.end_panel.visible:
		problems.append("old end panel still shown")
	if not main.hud.any_side_page_open():
		problems.append("side page not counted as open")
	main.get_window().size = Vector2i(1600, 900)   # headless windows start tiny
	main.hud._update_side()
	var board: Control = main.hud.result_page.get_node_or_null("Scoreboard")
	if board != null and -main.hud.side_panel.offset_left < maxf(430.0, board.get_combined_minimum_size().x):   # Tim 2026-12-24: it was cut off
		problems.append("result page narrower than the scoreboard: %d < %d" % [-main.hud.side_panel.offset_left, board.get_combined_minimum_size().x])
	if main.hud.side_cards.visible:
		problems.append("status cards not hidden under the result page")
	if not main.hud.truce_border._menu_open():
		problems.append("menu lock (truce border) does not see the result")
	# Job change #105 step 2: both end cues exist and are audible (not silent).
	for cue in ["victory", "defeat"]:
		if not G.sfx.has_cue(cue) or G.sfx.cue_length(cue) < 0.3:
			problems.append("end cue missing or silent: " + cue)
	# Job change #105 step 3: Time and Score count up from zero, then land on the final text.
	var panel: Node = main.hud.result_page.get_node_or_null("Scoreboard")
	if panel != null:
		var head: Label = panel.get_child(0).get_child(0)
		if head.text == S.text(d) or not head.text.contains("Score 0"):
			problems.append("count-up does not start at zero: " + head.text)
		var tw: Tween = panel.get_meta("countup")
		tw.custom_step(S.COUNT_UP_SECS + 0.1)
		if head.text != S.text(d):
			problems.append("count-up did not land on the final text: " + head.text)
		# Job change #105 step 6: stars label and comment line.
		var stars_lbl: Label = panel.get_meta("stars_label")
		if stars_lbl.text != S.star_line(d) or not stars_lbl.text.contains("of 3 stars"):
			problems.append("stars label wrong: " + stars_lbl.text)
		if S.star_comment(int(d["stars"])) == "" or not stars_lbl.get_parent().get_child(2).text.begins_with(S.star_comment(int(d["stars"]))):
			problems.append("stars comment line missing")
	else:
		problems.append("no scoreboard for count-up check")
	main.hud.panel_hide()
	if main.hud.result_page.visible or main.hud.result_page.get_node_or_null("Scoreboard") != null:
		problems.append("panel_hide did not clear the page")
	# Job change #105 step 4: the outcome line goes to the log now, the page waits RESULT_DELAY seconds.
	main._announce_end(true, d)
	var logged := false
	for row in main.hud.log_box.get_children():
		if row is Label and "Objective complete" in row.text:
			logged = true
	if not logged:
		problems.append("no 'Objective complete' line in the message log")
	if main.hud.result_page.visible:
		problems.append("result page shown before the delay")
	if main._end_tween == null or not main._end_tween.is_valid():
		problems.append("no delayed result page scheduled")
	if main._end_tween != null:
		main._end_tween.kill()
	# Job change #105 step 5: the fanfare option. on = banner + cue, quiet = banner only, off = neither.
	# The log line is written in every mode. The saved value is restored afterwards.
	var saved_fan: String = G.Features.fanfare()
	var fan_problems: Array = []
	for mode in ["on", "quiet", "off"]:
		G.Features.set_fanfare(mode)
		if is_instance_valid(main.hud._result_banner):
			main.hud._result_banner.free()
		main.hud._result_banner = null
		G.sfx.last_played = ""
		main._announce_end(false, d)
		var banner_shown: bool = is_instance_valid(main.hud._result_banner)
		var cue_played: bool = G.sfx.last_played == "defeat"
		var want_banner: bool = mode != "off"
		var want_cue: bool = mode == "on"
		if banner_shown != want_banner:
			fan_problems.append("%s: banner %s" % [mode, banner_shown])
		if cue_played != want_cue:
			fan_problems.append("%s: cue %s" % [mode, cue_played])
		if main._end_tween != null:
			main._end_tween.kill()
	G.Features.set_fanfare(saved_fan)
	if G.Features.fanfare() != saved_fan:
		fan_problems.append("option not restored")
	problems.append_array(fan_problems)
	main.hud.panel_hide()
	if not main.hud.side_cards.visible:
		problems.append("status cards not back after hide")
	var ok := problems.is_empty()
	print("RESULTPAGE %s problems=%s" % ["PASS" if ok else "FAIL", str(problems)])
	main.end_test()
