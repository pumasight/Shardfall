# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=fogbanks. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const FogBanks = preload("res://scripts/fogbanks.gd")   # Job change #101 step 2: patchy heavy fog (visual only)

func tick(_delta: float) -> void:
	var W = G.Weather
	var spots: Array = FogBanks.layout(G.MAP)
	var same: bool = spots == FogBanks.layout(G.MAP)
	var cover: float = float(spots.size()) / float(FogBanks.GRID * FogBanks.GRID)
	var cover_ok: bool = cover >= 0.3 and cover <= 0.4
	var inside := true
	for p in spots:
		if p.x <= 0.0 or p.y <= 0.0 or p.x >= G.MAP or p.y >= G.MAP:
			inside = false
	var root: Node3D = FogBanks.build(main, G.MAP)
	var kids_ok: bool = root.get_child_count() == FogBanks.FILL
	W.state = W.CLEAR
	FogBanks.update(root, W.on() and W.state == W.HEAVY_FOG)
	var hidden_clear: bool = not root.visible
	W.state = W.HEAVY_FOG
	FogBanks.update(root, W.on() and W.state == W.HEAVY_FOG)
	var shown_fog: bool = root.visible
	var moved := 0
	var max_off := 0.0
	for child in root.get_children():
		var base: Vector3 = child.get_meta("base")
		var off: float = Vector2(child.position.x - base.x, child.position.z - base.z).length()
		max_off = maxf(max_off, off)
		if off > 0.001:
			moved += 1
	var drift_ok: bool = moved > 0 and max_off <= FogBanks.DRIFT * 1.5
	root.queue_free()
	W.state = W.CLEAR
	# Job change #101 step 3: the look option cycles patchy -> classic -> patchy; unknown values reset to patchy.
	var saved_look: String = G.Features.fog_look()
	G.Features.set_fog_look("patchy")
	var look_cycle: bool = G.Features.next_fog_look("patchy") == "classic" and G.Features.next_fog_look("classic") == "patchy"
	var look_bogus: bool = G.Features.next_fog_look("bogus") == "patchy"
	G.Features.set_fog_look(saved_look)
	var look_ok: bool = look_cycle and look_bogus
	var ok: bool = same and cover_ok and inside and kids_ok and hidden_clear and shown_fog and drift_ok and look_ok
	print("FOGBANKS banks=%d cover=%.2f same=%s inside=%s kids=%s hidden_clear=%s shown_fog=%s moved=%d max_off=%.1f look=%s" % [
		spots.size(), cover, same, inside, kids_ok, hidden_clear, shown_fog, moved, max_off, look_ok])
	print("%s fogbanks" % ["PASS" if ok else "FAIL"])
	main.get_tree().quit()
