# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=highview. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## Job change #172 SHARDFALL_TEST=highview: a unit on a hill gets the card line, a flat one does not; the hover line
## names the height; a shot cut by height records the tag; the switch turns it all off; the map note needs a hill.
func tick(_delta: float) -> void:
	G.set_level(Vector2i(40, 40), Vector2i(6, 6), 2)
	var hill = main.spawn_unit("trooper", G.PLAYER, Vector3(85.0, 0.0, 85.0))
	var flat = main.spawn_unit("trooper", G.PLAYER, Vector3(20.0, 0.0, 20.0))
	hill.position = Vector3(85.0, 0.0, 85.0)
	flat.position = Vector3(20.0, 0.0, 20.0)
	main.selected = [hill]
	var on_card: bool = main.selection_text().find("On high ground: +25% range, +30% sight, -25% damage") >= 0
	main.selected = [flat]
	var flat_card: bool = main.selection_text().find("high ground") < 0
	var hover_hill: bool = G.HighView.ground_line(hill.position).find("High ground (height 2)") >= 0
	var hover_flat: bool = G.HighView.ground_line(flat.position) == ""
	var atk = main.spawn_unit("trooper", G.ENEMY, Vector3(78.0, 0.0, 85.0))
	atk.position = Vector3(78.0, 0.0, 85.0)
	G.HighView.last_tag = ""
	hill.take_damage(5.0, "bullet", atk)
	var tag: bool = G.HighView.last_tag.find("high ground") >= 0
	G.HighView.last_tag = ""
	flat.take_damage(5.0, "bullet", atk)   # same attacker is not below the flat unit: no tag
	var no_tag: bool = G.HighView.last_tag == ""
	G.Features.on("high_ground_view")   # loads the snapshot
	G.Features._snap["states"]["high_ground_view"] = "off"
	main.selected = [hill]
	var off_ok: bool = main.selection_text().find("high ground") < 0 and G.HighView.ground_line(hill.position) != "" and not G.HighView.on()
	G.Features._snap["states"].erase("high_ground_view")
	var saved_hills: Array = G.hills
	G.hills = []
	var note_none: bool = G.HighView.map_note() == ""
	G.hills = [{"hill": Vector2i(40, 40)}]
	var note_one: bool = G.HighView.map_note().find("1 hill.") >= 0
	G.hills = saved_hills
	var ok: bool = on_card and flat_card and hover_hill and hover_flat and tag and no_tag and off_ok and note_none and note_one
	print("HIGHVIEW %s card=%s flat_card=%s hover=%s/%s tag=%s no_tag=%s off=%s note=%s/%s" % ["PASS" if ok else "FAIL", on_card, flat_card, hover_hill, hover_flat, tag, no_tag, off_ok, note_none, note_one])
	main.get_tree().quit()
