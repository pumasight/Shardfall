# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=presets. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=supplydrop (#85 slice 2): a crate lands after 4 min, at most one at a time, the first unit to reach it
## (either team) gets the credits, an unclaimed crate expires, and events off means no crate.
## Illness (#86 slice 1): outbreaks are seeded and repeatable, sick troopers are slower and hit softer,
## they recover on their own, nobody dies, and the switch off means no outbreaks.
## Surprise attacks slice 1 (#85 amendment A): pure picks, seeded rolls, cooldown, switch, fair sides.
## SHARDFALL_TEST=presets (#94): each preset sets its switches, Custom shows after a hand change,
## tutorial levels run Classic for that game only. Uses a scratch features folder, never the player's file.
func tick(_delta: float) -> void:
	var F = G.Features
	var L = preload("res://scripts/levels.gd")
	var saved_dir: String = F.dir
	var saved_off: PackedStringArray = F.FORCED_OFF
	var saved_chosen: int = L.chosen
	F.dir = "user://presets_test/"
	DirAccess.make_dir_recursive_absolute(F.dir)
	F.FORCED_OFF = PackedStringArray()
	var ok := {}
	F.set_preset("classic")
	F.snapshot()
	ok["classic_switches"] = not F.on("events") and not F.on("surprise") and F.on("sensor")
	ok["classic_events"] = F.events_mult() == 0.0 and F.preset_status() == "classic"
	F.set_preset("standard")
	F.snapshot()
	ok["standard_switches"] = F.on("surprise") and F.on("recap") and F.on("weather")
	# Tim 2026-12-26: Standard is the core. The random extras are for Chaos, the officer stories have one switch.
	ok["standard_core"] = not ["events", "illness", "phantom", "breakthrough", "unknowns", "officer_stories", "prisoners", "officer_conscience", "allegations", "conscience", "choicepoints"].any(func(id): return F.on(id))
	F.set_state("officer_stories", "on")
	F.snapshot()
	ok["stories_switch"] = F.on("prisoners") and F.on("officer_conscience") and F.on("conscience") and not F.on("events")
	F.set_state("officer_stories", "auto")
	F.set_state("events", "on")
	F.snapshot()
	ok["one_by_hand"] = F.on("events") and not F.on("illness")
	F.set_state("events", "auto")
	L.chosen = 8   # its mission is about the Unknowns
	F.snapshot()
	ok["level_keeps"] = F.on("unknowns") and not F.on("events")
	L.chosen = 0
	F.snapshot()
	ok["standard_events"] = F.events_mult() == 0.5 and F.preset_status() == "standard"
	F.set_preset("chaos")
	F.snapshot()
	ok["chaos_events"] = F.events_mult() == 2.0 and F.on("weather") and F.on("events") and F.on("illness") and F.on("prisoners") and F.preset_status() == "chaos"
	ok["cycle"] = F.next_preset() == "classic"
	# Custom: one hand change breaks the match; putting it back restores the name.
	F.set_preset("standard")
	F.set_state("spies", "off")
	F.snapshot()
	ok["custom_detected"] = F.preset_status() == "custom" and F.preset_info().begins_with("Custom")
	F.set_state("spies", "auto")
	F.snapshot()
	ok["custom_restored"] = F.preset_status() == "standard"
	# Tutorial levels (1-3) force Classic for their own game; the saved preset stays Standard.
	F.set_preset("standard")
	var tut := []
	for lv in [1, 2, 3]:
		L.chosen = lv
		F.snapshot()
		tut.append(not F.on("surprise") and F.events_mult() == 0.0)
	ok["tutorial_classic"] = not tut.has(false)
	L.chosen = 0
	F.snapshot()
	ok["after_tutorial_standard"] = F.on("surprise") and F.events_mult() == 0.5 and F.preset() == "standard"
	# Restore the test globals.
	F.dir = saved_dir
	F.FORCED_OFF = saved_off
	L.chosen = saved_chosen
	var good := not ok.values().has(false)
	print("PRESETS %s %s" % ["PASS" if good else "FAIL", ok])
	main.end_test()
