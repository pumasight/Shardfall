# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=hoverinfo. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## #104 hover test: scenery kinds are found and named, the tag is two lines, enemy-only hidden things say nothing.
func tick(_delta: float) -> void:
	var tree_ok := false
	var rock_ok := false
	for cell in main.scenery_kind:
		var kind: String = main.scenery_kind[cell]
		var got: String = main.scenery_at_world(G.cell_center(cell)).get("kind", "")
		if kind == "tree" and got == "tree":
			tree_ok = true
		if kind == "rock" and got == "rock":
			rock_ok = true
	var crystal_ok := false
	var crystal_tag := ""
	if not G.crystals.is_empty():
		var cr = G.crystals[0]
		crystal_ok = main.scenery_at_world(cr.position).get("kind", "") == "crystal"
		crystal_tag = G.Info.tag_text(G.Info.scenery_text("crystal", cr.amount))
	var empty_ok := main.scenery_at_world(Vector3(-500.0, 0.0, -500.0)).is_empty()
	var foe = main.spawn_unit("trooper", G.ENEMY, Vector3(30.0, 0.0, 153.0))
	foe.visible = false
	var hidden_ok: bool = G.Info.tag_text(G.Info.text_for(foe)) == ""
	foe.visible = true
	var foe_tag: String = G.Info.tag_text(G.Info.text_for(foe))
	var tag_ok: bool = foe_tag.split("\n").size() == 2 and not foe_tag.contains("HP") and foe_tag.contains("(enemy)")
	var tag_lines_ok: bool = crystal_tag.split("\n").size() == 2 and crystal_tag.begins_with("Shard crystals")
	# Job change #104 option: the setting cycles tag -> off -> tag; the default is tag (saved value restored after).
	var saved_hover: String = G.Features.hover_mode()
	G.Features.set_hover_mode("tag")
	var opt_default: bool = G.Features.hover_mode() == "tag"
	var opt_cycle: bool = G.Features.next_hover_mode("tag") == "off" and G.Features.next_hover_mode("off") == "tag"
	var opt_bogus: bool = G.Features.next_hover_mode("bogus") == "tag"
	G.Features.set_hover_mode(saved_hover)
	var opt_ok: bool = opt_default and opt_cycle and opt_bogus
	# #161: an own Power Plant's tag shows power used / made and this plant's output
	var pp = null
	for b in G.buildings:
		if b.team == G.PLAYER and b.kind == "power":
			pp = b
			break
	var power_ok := false
	if pp != null:
		var pt: String = G.Info.tag_text(G.Info.text_for(pp))
		power_ok = pt.split("\n").size() == 2 and pt.contains("Power: %d used / %d made" % [G.power_used(G.PLAYER), G.power_made(G.PLAYER)]) and pt.contains("this plant +")
	var ok: bool = tree_ok and rock_ok and crystal_ok and empty_ok and hidden_ok and tag_ok and tag_lines_ok and opt_ok and power_ok
	print("hoverinfo: power plant tag %s" % power_ok)
	print("hoverinfo: trees %s rocks %s crystal %s empty %s hidden %s tag %s option %s" % [tree_ok, rock_ok, crystal_ok, empty_ok, hidden_ok, tag_ok and tag_lines_ok, opt_ok])
	print("hoverinfo: PASS" if ok else "hoverinfo: FAIL")
	main.get_tree().quit()
