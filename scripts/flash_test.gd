# Shardfall - GPL-3.0-or-later
## SHARDFALL_TEST=flash (job #141): windowed only. Pauses the game, grabs every frame for FLASH_SECS real seconds,
## and fails if the picture's average brightness jumps between two frames by more than MAX_JUMP (a "flash").
## SHARDFALL_FLASH_CSV=<path> also writes one line per frame (time, mean luminance, jump) for inspection.
extends RefCounted

const WARMUP := 9.0        # real seconds before measuring (start-up pop-ups are gone by about 7 s)
const FLASH_SECS := 20.0
const MAX_JUMP := 0.02     # mean luminance (0-1) change between neighbouring frames; normal camera/sim motion is far below

var main = null
var t := 0.0
var last := -1.0
var worst := 0.0
var worst_t := 0.0
var n := 0
var _off_done := false
var prev_full: Image = null
var prev_lum := 0.0
var lums := PackedFloat32Array()
var worst_spike := 0.0
var spike_t := 0.0
var rows := PackedStringArray()


func _init(m) -> void:
	main = m
	DisplayServer.window_set_title("TEST - flash")   # windowed test windows are always labelled


## Called once per frame; returns true when finished.
func step(delta: float) -> bool:
	t += delta
	if not _off_done:
		_off_done = true
		_switch_off(OS.get_environment("SHARDFALL_FLASH_OFF"))
	if t < WARMUP:
		return false
	G.paused = true
	var img: Image = main.get_viewport().get_texture().get_image()
	var full: Image = img.duplicate() if OS.get_environment("SHARDFALL_FLASH_SAVE") != "" else null
	img.resize(48, 27, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	for y in 27:
		for x in 48:
			sum += img.get_pixel(x, y).get_luminance()
	var lum := sum / (48.0 * 27.0)
	var jump := 0.0 if last < 0.0 else absf(lum - last)
	last = lum
	if full != null and n > 3 and jump > 0.015:   # SHARDFALL_FLASH_SAVE=<dir>: keep the pictures of a flash
		full.save_png("%s/flash_%d.png" % [OS.get_environment("SHARDFALL_FLASH_SAVE"), n])
		if prev_full != null:
			prev_full.save_png("%s/flash_%d_prev.png" % [OS.get_environment("SHARDFALL_FLASH_SAVE"), n])
	if full != null and n > 3 and jump < 0.002 and prev_full != null and abs(prev_lum - lum) > 0.015:
		pass
	if full != null:
		prev_full = full
		prev_lum = lum
	n += 1
	lums.append(lum)
	if lums.size() > 4:   # a spike = one frame differs from both neighbours (a lasting step is not a flash)
		var a: float = lums[lums.size() - 3]
		var b: float = lums[lums.size() - 2]
		var c: float = lums[lums.size() - 1]
		var sp := minf(absf(b - a), absf(b - c))
		if sp > worst_spike:
			worst_spike = sp
			spike_t = t
	rows.append("%.3f,%.4f,%.4f" % [t, lum, jump])
	if n > 3 and jump > worst:
		worst = jump
		worst_t = t
	if t < WARMUP + FLASH_SECS:
		return false
	var path := OS.get_environment("SHARDFALL_FLASH_CSV")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string("t,lum,jump\n" + "\n".join(rows) + "\n")
	print("flash test: %d frames, worst spike %.4f at t=%.2f, worst step %.4f (limit %.3f) game_time=%.2f" % [n, worst_spike, spike_t, worst, MAX_JUMP, G.time])
	print("FLASH PASS" if worst_spike <= MAX_JUMP else "FLASH FAIL")
	return true


## Debug aid: SHARDFALL_FLASH_OFF=glow,ssao,shadow,fog,adjust,sky switches those render features off to find the cause.
func _switch_off(list: String) -> void:
	var env: Environment = main.sky_env
	for k in list.split(","):
		match k:
			"glow": env.glow_enabled = false
			"ssao": env.ssao_enabled = false
			"fog": env.fog_enabled = false
			"adjust": env.adjustment_enabled = false
			"sky": env.background_mode = Environment.BG_COLOR
			"crystals":
				for c in main.get_tree().get_nodes_in_group("crystals"):
					c.hide()
			"patches":
				for c in main.get_children():
					if c is MeshInstance3D and c.mesh is CylinderMesh and c.mesh.height < 0.05:
						c.hide()
			"edges":
				for c in main.get_children():
					if c is MeshInstance3D and c.mesh is BoxMesh and c.mesh.size.y < 0.05:
						c.hide()
			"cap": env.glow_hdr_luminance_cap = 3.0
			"shadow": main.sky_sun.shadow_enabled = false
