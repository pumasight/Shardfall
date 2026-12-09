# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=shroud. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const Shroud = preload("res://scripts/shroud.gd")   # Job change #110: rolling fog texture (visual only)

## Job change #81 step 2 SHARDFALL_TEST=weather: sight multipliers per state (ground, air, sensor unchanged),
## bombers grounded in rain, same rule for the enemy, feature switch gives exact old sight, the weather
## sequence is the same for the same seed, and a forecast fires 20-40 s before each change.
## Job change #101 step 2 SHARDFALL_TEST=fogbanks: the patchy banks cover about a third of the map (with gaps),
## the layout is the same every run, they are shown only in heavy fog, and they drift only a little.
## Job change #110 SHARDFALL_TEST=shroud: three states per cell, remembered after sight leaves, no sight outside the map.
func tick(_delta: float) -> void:
	var s = Shroud.new()
	var p := Vector3(40, 0, 40)
	var never0: bool = s.state_at(p) == Shroud.NEVER and s.explored_share() == 0.0
	s.stamp([[p, 10.0]])
	var now_ok: bool = s.state_at(p) == Shroud.NOW and s.state_at(Vector3(40, 0, 60)) == Shroud.NEVER
	var share1: float = s.explored_share()
	s.stamp([[Vector3(150, 0, 150), 10.0]])   # the eye moved away
	var mem_ok: bool = s.state_at(p) == Shroud.MEMORY and s.state_at(Vector3(150, 0, 150)) == Shroud.NOW
	var share2: float = s.explored_share()
	s.stamp([[Vector3(-50, 0, -50), 30.0], [Vector3(500, 0, 500), 30.0]])   # off the map: no crash
	var edge_ok: bool = s.state_at(Vector3(-1, 0, 5)) == Shroud.NEVER
	var shade_ok: bool = Shroud.shade(Shroud.NOW) == 0 and Shroud.shade(Shroud.MEMORY) < Shroud.shade(Shroud.NEVER) and Shroud.shade(Shroud.MEMORY) > 0
	var t0 := Time.get_ticks_usec()
	var eyes := []
	for i in range(60):
		eyes.append([Vector3(10 + i * 3, 0, 20 + i * 2), 24.0])
	s.stamp(eyes)
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
	var seeded = Shroud.new()
	var ex := PackedFloat32Array()
	ex.resize(G.XC * G.XC)
	ex.fill(-1.0)
	ex[0] = 5.0
	seeded.seed_from_explored(ex, G.XC)
	var seed_ok: bool = seeded.state_at(Vector3(2, 0, 2)) == Shroud.MEMORY and seeded.state_at(Vector3(150, 0, 150)) == Shroud.NEVER
	var ok: bool = never0 and now_ok and share1 > 0.005 and mem_ok and share2 > share1 and edge_ok and shade_ok and seed_ok and ms < 50.0
	print("SHROUD never0=%s now=%s mem=%s share=%.3f->%.3f edge=%s shade=%s seed=%s stamp60=%.1fms" % [never0, now_ok, mem_ok, share1, share2, edge_ok, shade_ok, seed_ok, ms])
	print("%s shroud" % ["PASS" if ok else "FAIL"])
	main.get_tree().quit(0 if ok else 1)
