# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=mapchoice. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const MapChoice = preload("res://scripts/map_choice.gd")   # #143: skirmish map choice

## SHARDFALL_TEST=mapchoice (#143): the skirmish map option, its env route, memory, save/replay tags, and a desert start.
func tick(_delta: float) -> void:
	var problems: Array = []
	var MC = MapChoice
	var MM = preload("res://scripts/mission_memory.gd")
	for v in ["SHARDFALL_MAP_CHOICE", "SHARDFALL_CROSSING", "SHARDFALL_MAP", "SHARDFALL_RIVER", "SHARDFALL_BRIDGE", "SHARDFALL_FERRY"]:
		OS.set_environment(v, "")
	MC.kind_now = "desert"
	MC.crossing_now = "both"
	if MC.forest() or MC.river() or MC.tag() != "desert":
		problems.append("desert default wrong")
	if not G.tree_cells.is_empty() or not G.water.is_empty():
		problems.append("desert map has trees or water")
	MC.kind_now = "forest"
	if not MC.forest() or MC.river() or MC.bridge() or MC.tag() != "forest":
		problems.append("forest choice wrong")
	if MC.forest(false):
		problems.append("a campaign level must ignore the menu choice")
	MC.kind_now = "river"
	for c in [["bridge", true, false], ["ferry", false, true], ["both", true, true]]:
		MC.crossing_now = c[0]
		if MC.bridge() != c[1] or MC.ferry() != c[2] or MC.tag() != "river:" + c[0]:
			problems.append("crossing %s wrong" % c[0])
	if MC.next_kind("desert") != "forest" or MC.next_kind("river") != "desert" or MC.next_crossing("both") != "bridge":
		problems.append("cycling wrong")
	# env route wins and the old env vars still work
	OS.set_environment("SHARDFALL_MAP_CHOICE", "forest")
	if MC.kind() != "forest" or MC.river():
		problems.append("env choice ignored")
	OS.set_environment("SHARDFALL_MAP_CHOICE", "")
	OS.set_environment("SHARDFALL_MAP", "forest")
	OS.set_environment("SHARDFALL_RIVER", "1")
	OS.set_environment("SHARDFALL_FERRY", "1")
	if MC.tag() != "river:ferry":
		problems.append("old env vars not read: " + MC.tag())
	for v in ["SHARDFALL_MAP", "SHARDFALL_RIVER", "SHARDFALL_FERRY"]:
		OS.set_environment(v, "")
	# memory file
	var old_path: String = MM.path
	MM.path = "user://mapchoice_test.cfg"
	DirAccess.remove_absolute(MM.path)
	if not MM.get_map().is_empty():
		problems.append("memory not empty at start")
	MM.put_map("river", "ferry")
	MM.put_for(0, 1.0, "")   # the speed row must not wipe the map row
	var m: Dictionary = MM.get_map()
	if m.get("kind") != "river" or m.get("crossing") != "ferry":
		problems.append("memory lost the map")
	DirAccess.remove_absolute(MM.path)
	MM.path = old_path
	# save / replay tags
	MC.kind_now = "desert"
	MC.apply_tag("river:bridge")
	if MC.kind_now != "river" or MC.crossing_now != "bridge":
		problems.append("apply_tag failed")
	MC.apply_tag("junk:zzz")
	if MC.kind_now != "river":
		problems.append("junk tag changed the choice")
	if str(preload("res://scripts/savegame.gd").capture(main).get("map_choice", "")) != "river:bridge":
		problems.append("save file lacks the map choice")
	MC.kind_now = "desert"
	MC.crossing_now = "both"
	print("MAPCHOICE %s %s" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems)])
	main.get_tree().quit()
