# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=sound. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=truce (Job change #51): during a truce a tank and an enemy trooper 8 m apart do not shoot, a move
## order still works and a hidden IED still goes off; the truce ends by itself and fighting resumes; an attack order
## breaks a truce at once; two seeds roll different schedules.
## Job change #60: audio buses exist, every cue is generated, mute stops playback.
func tick(_delta: float) -> void:
	var problems: Array = []
	if AudioServer.get_bus_count() < 1:
		problems.append("no audio bus")
	for n in ["gun", "cannon", "boom", "blip", "bell", "chime", "warn", "click", "rustle", "mortar"]:
		if not G.sfx._streams.has(n):
			problems.append("missing cue " + n)
	G.sfx.last_played = ""
	G.sfx.play("bell")
	if G.sfx.last_played != "bell":
		problems.append("unmuted play did not start")
	G.sfx.muted = true
	G.sfx.last_played = ""
	G.sfx.play("chime")
	if G.sfx.last_played != "":
		problems.append("muted play started a sound")
	G.sfx.muted = false
	for n in ["gun", "cannon", "rocket", "thud", "boom", "mortar", "blip", "click"]:
		if not G.sfx.from_file.has(n):
			problems.append("real sound file not loaded: " + n)
	print("SOUND %s %s (cues=%d)" % ["PASS" if problems.is_empty() else "FAIL", "; ".join(problems), G.sfx._streams.size()])
	main.get_tree().quit()
