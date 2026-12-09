# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=difficulty. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const AiScript = preload("res://scripts/ai.gd")

## SHARDFALL_TEST=difficulty (change #62): each level keeps its roll inside its range, the averages rise
## Easy < Normal < Hard, and a higher roll thinks faster (so Hard reacts faster than Easy).
func tick(_delta: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62
	var means := []
	var ok := true
	for d in 3:
		var lo := 99
		var hi := 0
		var sum := 0
		for i in 400:
			var v: int = AiScript.roll_intel(rng, d)
			lo = mini(lo, v)
			hi = maxi(hi, v)
			sum += v
		var r: Array = AiScript.DIFFICULTY_RANGE[d]
		ok = ok and lo >= r[0] and hi <= r[1]
		means.append(float(sum) / 400.0)
		print("difficulty %s: roll %d-%d mean %.1f" % [G.Features.DIFFICULTY_NAMES[d], lo, hi, means[d]])
	var easy = AiScript.new()
	easy.intel = 4
	var hard = AiScript.new()
	hard.intel = 17
	var faster: bool = hard.think_gap() < easy.think_gap()
	print("think gap easy %.2f hard %.2f" % [easy.think_gap(), hard.think_gap()])
	easy.free()
	hard.free()
	ok = ok and means[0] < means[1] and means[1] < means[2] and faster
	print("DIFFICULTY %s" % ["PASS" if ok else "FAIL"])
	main.get_tree().quit()
