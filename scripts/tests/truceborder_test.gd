# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=truceborder. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=truceborder (Job change #73): war = solid red frame, truce = dashed green, colourblind = blue/orange;
## a state change flashes once; the frame ignores the mouse; it hides behind a menu panel and at game end.
func tick(_delta: float) -> void:
	var b = G.hud.truce_border
	var problems: Array = []
	var was_truce: bool = G.Truce.active
	var lvl_vis: bool = G.hud.level_panel.visible
	G.Truce.active = false
	b.flash = 0.0
	b.step(0.0)
	if b.state != "war" or b.is_dashed(b.state) or not b.colour_for("war", false).r > b.colour_for("war", false).g:
		problems.append("war frame wrong (state=%s)" % b.state)
	G.Truce.active = true
	b.step(0.0)
	var tc: Color = b.colour_for("truce", false)
	if b.state != "truce" or not b.is_dashed(b.state) or not (tc.g > tc.r):
		problems.append("truce frame wrong (state=%s)" % b.state)
	if b.flash < 0.99:
		problems.append("no flash on change (flash=%.2f)" % b.flash)
	b.step(0.5)
	if absf(b.flash - 0.5) > 0.01:
		problems.append("flash does not fade (%.2f)" % b.flash)
	var cb_t: Color = b.colour_for("truce", true)
	var cb_w: Color = b.colour_for("war", true)
	if not (cb_t.b > cb_t.r and cb_w.r > cb_w.b and cb_w.g > cb_w.b):
		problems.append("colourblind palette is not blue/orange")
	if b.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		problems.append("frame takes mouse input")
	# Job change #99: the frame must cover the whole window, whatever size it was left at.
	b.size = Vector2(100, 100)
	b.position = Vector2(40, 40)
	b._process(0.0)
	var vr: Vector2 = G.hud.get_viewport().get_visible_rect().size
	if b.size != vr or b.position != Vector2.ZERO:
		problems.append("frame does not cover the window (size %s vs %s)" % [b.size, vr])
	# Job change #99b: the frame must draw above the HUD (and so above the side panel).
	var fl = b.get_parent()
	if not (fl is CanvasLayer and fl.layer > G.hud.layer):
		problems.append("frame is not above the HUD layer")
	G.hud.level_panel.visible = true
	b.step(0.0)
	if b.state != "":
		problems.append("frame shown behind a menu")
	G.hud.level_panel.visible = lvl_vis
	G.Truce.active = was_truce
	b.flash = 0.0
	b.step(0.0)
	print("TRUCEBORDER %s %s" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems)])
	main.get_tree().quit()
