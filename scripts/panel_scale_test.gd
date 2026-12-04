# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=panelscale (#127): card contents scale with the card, clamped 0.5-2.0, fonts never below MIN_FONT (10), fit to contents, switch per card.
extends RefCounted


static func _fonts(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Button or c is Label:
			out.append(c.get_theme_font_size("font_size"))
		_fonts(c, out)


static func run(main: Node) -> void:
	var pl = G.hud.panel_layout
	var res := {}
	pl.window_size = func(): return Vector2(2560, 1440)
	var n := 0
	for t in pl._bz.keys():
		n += 1
		var z: Dictionary = pl._bz[t]
		var body: Control = z["body"]
		var base: Array = []
		_fonts(body, base)
		pl.set_body_size(t, z["def"] * 0.1)   # far below the minimum: clamps up, scale floors at 0.5
		var small: float = pl.scale_of(t)
		var fs: Array = []
		_fonts(body, fs)
		var fonts_ok := true
		for f in fs:
			if f < pl.MIN_FONT:
				fonts_ok = false
		pl.set_body_size(t, z["def"] * 1.5)
		var big: float = pl.scale_of(t)
		pl.set_scale_on(t, false)
		var off: float = pl.scale_of(t)
		var off_fonts: Array = []
		_fonts(body, off_fonts)
		pl.set_scale_on(t, true)
		pl.set_body_size(t, z["def"] * 0.3)
		pl.fit_to_contents(t)   # #129 step 5
		var fit_ok: bool = pl.scale_of(t) == 1.0 and not pl.body_sizes.has(t)
		pl.reset_body_size(t)
		var back: float = pl.scale_of(t)
		res[t] = small >= 0.5 and small <= 1.0 and fonts_ok and big <= 2.0 and (big > 1.0 or not z["use_h"]) \
			and fit_ok and off == 1.0 and off_fonts == base and back == 1.0
		if not res[t]:
			print("panelscale ", t, " small=", small, " big=", big, " off=", off, " fonts_ok=", fonts_ok, " base=", base, " off_fonts=", off_fonts, " back=", back)
	res["cards_found"] = n >= 3
	pl.window_size = Callable()
	var ok := true
	for k in res:
		if not res[k]:
			ok = false
	print("panelscale: ", res)
	print("panelscale: PASS" if ok else "panelscale: FAIL")
	main.get_tree().quit()
