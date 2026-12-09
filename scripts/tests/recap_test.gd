# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=recap. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=fatigue (Job change #67): no fatigue before the midgame, about 1% a minute after it, capped at 15%,
## a loser drifts a bit faster, a truce recovers, and the income multiplier keeps fractional credits.
## SHARDFALL_TEST=events (Job change #85 slice 1): crystal surge/blight. Same seed = same events, intensity off = none,
## the first three minutes are quiet, a stalemate doubles-or-more the rate, and every field is back to normal after an event.
## Game recap (#88 slice 1): timeline entries, the markdown text and the exported file.
func tick(_delta: float) -> void:
	# Slice 3: the panel text equals the markdown (file text) and toggles off.
	G.Recap.reset()
	G.Recap.note("event", "both", "crystal surge in one shard field")
	var md3: String = G.Recap.markdown("won")
	G.Recap.export("won")
	G.Recap.toggle_panel(main.hud)
	var panel_node: Node = main.hud.get_node_or_null("RecapPanel")
	var panel_text: String = panel_node.find_child("RecapText", true, false).text if panel_node != null else ""
	var panel_ok: bool = panel_node != null and panel_text == md3
	G.Recap.toggle_panel(main.hud)
	var panel_closed: bool = main.hud.get_node_or_null("RecapPanel") == null
	panel_ok = panel_ok and panel_closed
	# Slice 2: a truce start and end are on the timeline.
	G.Recap.reset()
	G.Truce.reset()
	G.Truce.start(30.0)
	G.Truce.stop(-1, "The truce ran out.")
	var truce_ok: bool = G.Recap.entries.size() == 2 and G.Recap.entries[0].kind == "truce" and G.Recap.entries[1].kind == "truce"
	G.Recap.reset()
	G.Recap.note("event", "both", "crystal surge in one shard field")
	G.Recap.note("weather", "both", "storm weather")
	G.Recap.note("end", "you", "game won")
	var md: String = G.Recap.markdown("won")
	var path: String = G.Recap.export("won")
	var f := FileAccess.open(path, FileAccess.READ) if path != "" else null
	var saved := f.get_as_text() if f != null else ""
	var ok := {
		"entries": G.Recap.entries.size() == 3,
		"timeline": md.find("## Timeline") >= 0 and md.find("[weather] storm weather") >= 0,
		"why": md.find("## Why it went this way") >= 0,
		"file_written": path != "" and saved == md,
		"seed_label": G.Recap.seed_label != "",
		"truce_timeline": truce_ok,
		"panel_text": panel_ok,
	}
	# Slice 4 (#88): the recap feature switch. Off = no file and no panel.
	var prev_off = G.Features.FORCED_OFF
	G.Features.FORCED_OFF = PackedStringArray(["recap"])
	var off_path: String = G.Recap.export("won")
	G.Recap.toggle_panel(main.hud)
	ok["switch_off"] = off_path == "" and main.hud.get_node_or_null("RecapPanel") == null
	G.Features.FORCED_OFF = prev_off
	var all := true
	for k in ok:
		all = all and ok[k]
	print("RECAP ", "PASS" if all else "FAIL", " ", ok, " file=", path)
	main.get_tree().quit()
