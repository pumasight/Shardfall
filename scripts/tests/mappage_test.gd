# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=mappage. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const LevelsScript = preload("res://scripts/levels.gd")
const MapChoice = preload("res://scripts/map_choice.gd")   # #143: skirmish map choice

## SHARDFALL_TEST=mappage (#148): the mission page shows Skirmish first plus the map controls; the running game's map matches
## EXPECT_MAP (desert / forest / river; run with SHARDFALL_MAP_CHOICE or SHARDFALL_LEVEL=1 for a desert campaign start).
func tick(_delta: float) -> void:
	var shot := OS.get_environment("MAPPAGE_SHOT")   # screenshot of the open mission page (windowed, Xvfb)
	if shot != "":
		if main.test_t < 0.5:
			return
		if not main._mappage_shot_open:
			main._mappage_shot_open = true
			DisplayServer.window_set_title("TEST - mission page")
			G.hud.open_mission_page()
			return
		if main.test_t < 2.5:
			return
		main.get_viewport().get_texture().get_image().save_png(shot)
		main.get_tree().quit()
		return
	if main.test_t < 0.5:
		return
	var p: Array = []
	var texts: Array = []
	var first_entry := ""
	var skirmish_first := false
	for b in G.hud.level_panel.find_children("*", "Button", true, false):
		texts.append(b.text)
		if first_entry == "" and b.has_meta("level_entry"):
			first_entry = b.text
	skirmish_first = first_entry.begins_with("Skirmish")
	if not skirmish_first:
		p.append("no Skirmish button first: " + first_entry)
	var has_map := false
	var has_cross := false
	for t in texts:
		has_map = has_map or str(t).begins_with("Map:")
		has_cross = has_cross or str(t).begins_with("River crossing:")
	if not (has_map and has_cross):
		p.append("map controls missing on the mission page")
	var want := OS.get_environment("EXPECT_MAP")
	var water: bool = not G.water.is_empty()
	var forest: bool = not G.tree_cells.is_empty()
	if want == "desert" and (water or MapChoice.tag(main.level.is_empty()) != "desert"):
		p.append("expected desert, got water=%s tag=%s" % [water, MapChoice.tag(main.level.is_empty())])
	if want == "forest" and (water or not forest):
		p.append("expected forest without water: water=%s trees=%s" % [water, forest])
	if want == "river" and not (water and forest):
		p.append("expected forest with a river: water=%s trees=%s" % [water, forest])
	if want == "campaign_desert" and (water or main.level.is_empty()):
		p.append("expected a desert campaign level")
	# pointing at a campaign mission greys the controls
	var txt: String = MapChoice.mission_map_text({"name": "Forest Road", "map": "forest"})
	if txt != "Forest Road has its own map (a forest). Pick another below, or keep it.":
		p.append("mission map text: " + txt)
	# #149: the Mission map button, its cycle and the greyed choices
	var has_pm := false
	for b in G.hud.level_panel.find_children("*", "Button", true, false):
		has_pm = has_pm or b.has_meta("mission_map_button")
	if not has_pm:
		p.append("no Mission map button")
	var l1: Dictionary = LevelsScript.get_level(1)
	var l7: Dictionary = LevelsScript.get_level(7)
	if MapChoice.next_pick(l1, "") != "forest" or MapChoice.next_pick(l1, "forest") != "river" or MapChoice.next_pick(l1, "river") != "":
		p.append("L1 map cycle wrong")
	if MapChoice.next_pick(l7, "") != "river" or MapChoice.next_pick(l7, "river") != "":
		p.append("L7 cycle must skip desert")
	if MapChoice.blocked(l7, "desert") == "" or MapChoice.blocked(l1, "desert") != "":
		p.append("blocked() wrong")
	print("MAPPAGE %s %s %s" % [want, "PASS" if p.is_empty() else "FAIL", "; ".join(p)])
	main.get_tree().quit()
