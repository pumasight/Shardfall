# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=music. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

## SHARDFALL_TEST=music (#123): calm -> combat on a player hit, enemy hits ignored, back to calm after 20 s,
## crossfade ramps over 3 s, sting fades the tracks, mute/switch silence it, nothing plays in headless.
func tick(_delta: float) -> void:
	var m = preload("res://scripts/music.gd").new()
	main.add_child(m)
	var bad := []
	m.new_game()
	m.tick(4.0)
	if m.mood != "calm" or absf(m.mix["calm"] - 1.0) > 0.01:
		bad.append("calm should be full after 4 s: %s" % str(m.mix))
	m.note_hit(1)
	if m.mood != "calm":
		bad.append("an enemy hit changed the mood")
	m.note_hit(G.PLAYER)
	m.tick(1.5)
	if m.mood != "combat" or not (m.mix["combat"] > 0.4 and m.mix["combat"] < 0.6 and m.mix["calm"] > 0.4 and m.mix["calm"] < 0.6):
		bad.append("crossfade not half way after 1.5 s: %s" % str(m.mix))
	m.tick(1.6)
	if m.mix["combat"] < 0.99 or m.mix["calm"] > 0.01:
		bad.append("crossfade not done after 3.1 s: %s" % str(m.mix))
	m.tick(15.0)
	m.note_hit(G.PLAYER)   # a new hit restarts the quiet timer
	m.tick(15.0)
	if m.mood != "combat":
		bad.append("went calm only 15 s after the last hit")
	m.tick(6.0)
	if m.mood != "calm":
		bad.append("did not return to calm after 21 s quiet")
	m.tick(4.0)
	m.set_menu(true)
	m.tick(4.0)
	if m.mood != "menu" or m.mix["menu"] < 0.99:
		bad.append("menu mood failed")
	m.note_hit(G.PLAYER)
	if m.mood != "menu":
		bad.append("a hit changed the menu mood")
	m.set_menu(false)
	if m.mood != "calm":
		bad.append("closing the menu did not return to calm")
	m.sting(true)
	if m.last_sting != "victory" or m.mix["calm"] > 0.21:
		bad.append("sting should fade the tracks: %s" % str(m.mix))
	m.tick(4.0)
	if m.mix["calm"] > 0.01:
		bad.append("calm still audible under the sting")
	# switch, volume and mute
	m.new_game()
	m.enabled = true
	G.sfx.muted = false
	var a1: bool = m.audible()
	m.enabled = false
	var a2: bool = m.audible()
	m.enabled = true
	G.sfx.muted = true
	var a3: bool = m.audible()
	G.sfx.muted = false
	if not a1 or a2 or a3:
		bad.append("audible() wrong: on=%s switch_off=%s muted=%s" % [a1, a2, a3])
	var v0: float = m.volume
	m.volume = 0.1
	var v1: float = m.next_volume()
	m.volume = v0
	if absf(v1 - 0.25) > 0.01:
		bad.append("volume step 0.1 -> %s, expected 0.25" % v1)
	if m._players.size() != 0:
		bad.append("players were created in headless")
	for b in bad:
		print("MUSIC FAIL ", b)
	print("MUSIC PASS" if bad.is_empty() else "MUSIC FAIL (%d)" % bad.size())
	main.get_tree().quit()
