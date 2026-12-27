# Shardfall - GPL-3.0-or-later
extends RefCounted
## The F1 help panel. Rebuilt from the keymap table (keymap.gd ROWS), so a rebound key shows the
## player's own key and the panel cannot list a key that does not exist. Layout: two columns of
## short sections (quick start, selecting, orders, groups, staff, buildings, camera, panels, menu,
## legend, tips). The test SHARDFALL_TEST=helpsync checks that every keymap row appears here.

const KeymapScript = preload("res://scripts/keymap.gd")

const COL_W := 470.0     # width of one column
const KEY_W := 150.0     # key label column (monospace)
const DESC_W := 300.0    # description column (one line each; the test keeps them short)
const KEY_MAX := 18      # longest key label the test allows
const DESC_MAX := 58     # longest description the test allows (fits DESC_W at the panel font)
const KEY_COLOR := Color(1.0, 0.86, 0.45)
const HEAD_COLOR := Color(0.55, 0.82, 1.0)
const TEXT_COLOR := Color(0.92, 0.93, 0.96)

# Keymap rows with no key (text-only) get their key label here.
const TEXT_KEYS := {
	"select": "Left-drag", "group_set": "1-9, 0", "selectall": "Ctrl+A", "group_add": "Ctrl / Shift+1-9", "scroll": "WASD / arrows",
	"rmb_drag": "Middle-drag", "rally": "Right-click", "shift_rmb": "Shift+Right-click", "quit": "Ctrl+Q, window X",
}

# Shorter wording for the panel where the keymap text is longer than DESC_MAX.
const SHORT := {
	"report": "save a folder for a bug report",
	"select": "select units (double-click: all of that type)",
	"group_set": "pick officer 1-10 (tap twice: go there)",
	"selectall": "select the whole army for a push",
	"camback": "camera back to before the last jump",
	"squadnext": "next squad: select it and centre",
	"squadprev": "previous squad: select it and centre",
	"group_add": "groups of your own, when officer keys are off",
	"scroll": "screen edges too; Q / E rotate; wheel zooms",
	"rmb_drag": "pan the camera",
	"rally": "ground, with a barracks or factory selected",
	"shift_rmb": "queue a waypoint (hold Shift only while clicking)",
	"orders": "posts A, B, C: right-click adds; Shift+{ clears",
	"orders_end": "how the next post ends: never, timer, clear, hurt",
	"testcard": "things to play and check: Pass or Broken",
	"rollcall": "list members and jobs of the selected squad",
	"quit": "quit (asks first if progress is unsaved)",
}

# Quick start: the first things to learn, in order. Keys come from the keymap, so rebinds show.
static func _k(id: String) -> String:
	return KeymapScript.key_name(KeymapScript.bound_key(id))


static func _quick() -> Array:
	return [
		["Select", "left-drag a box, or click a unit"],
		["Move / attack", "right-click the ground or an enemy"],
		["Attack-move", "%s, then left-click: fight on the way" % _k("f")],
		["Guard", "1 select, 2 press %s, 3 click a friendly unit" % _k("a")],
		["Patrol", "%s: click points, right-click starts; fights on the way" % _k("comma")],
		["Officers", "1-9 and 0 pick an officer, tap twice to go there"],
		["Build", "click a building: its panel has queue and rally"],
		["Pause", "%s pauses; Esc cancels a mode or opens the menu" % _k("space")],
	]


## Sections in display order. Each: title, column (0 left, 1 right), and rows.
## A row is an action id (taken from keymap.gd) or a static ["key label", "text"] pair (id = "").
static func sections() -> Array:
	return [
		{"title": "QUICK START", "column": 0, "rows": _quick()},
		{"title": "SELECTING", "column": 0, "rows": ["select", "tab", "camback", "idle", "undo",
			["Click", "a soldier: its squad (Alt+click: one unit)"],
			["Double-click", "a unit: all of that type; a building: all of that kind"]]},
		{"title": "ORDERS", "column": 0, "rows": [["Right-click", "move, attack, or send harvesters to crystals"],
			"f", "x", "comma", "a", "shift_rmb", "orders", "orders_end", "g", "j", "e"]},
		{"title": "GROUPS AND SQUADS", "column": 0, "rows": ["selectall", "group_set", "group_add", "group_flags", "squadnext", "squadprev",
			"k", "r", "enter", "rollcall"]},
		{"title": "STAFF AND DOCTRINE", "column": 1, "rows": ["o", "u", "p", "b", "y", "n", "away", "truce"]},
		{"title": "BUILDINGS AND PRODUCTION", "column": 1, "rows": ["rally", "repeat", "road", "ied", "policy", "respond", "decide",
			["Click a building", "its panel: queue, cancel, rally"],
			["Right-click button", "cancel one queued unit"]]},
		{"title": "CAMERA", "column": 1, "rows": ["scroll", "rmb_drag", "h", "f3", ["Wheel", "zoom in and out"],
			["High ground", "^ = on a hill: sees and shoots farther"],
			["Crystal bar", "over a field: how much crystal is left"]]},
		{"title": "INFORMATION AND PANELS", "column": 1, "rows": ["i", "overview", "m", "f2", "f4", "f10", "testcard",
			"f11", "report", "f12", "screenshot", "movie"]},
		{"title": "TIME AND MENU", "column": 1, "rows": ["space", "t", "slower", "faster", "skip", "esc", "quit", "f1", "f5", "f8", "f9"]},
		{"title": "LEGEND", "column": 1, "rows": [["Green +", "on a trooper: sick (slower, weaker)"],
			["Top banner", "a click mode is on (Esc cancels)"],
			["Screen frame", "green dashed = truce, red solid = war"],
			["Unit flags", "group numbers (C hides them)"]]},
		{"title": "TIPS", "column": 1, "rows": [["", "Shot at while moving: stop, fire back, carry on"],
			["", "Harvesters also salvage wrecks and building rubble"],
			["", "Damaged vehicles: park near the War Factory"],
			["", "Officers have a conscience: harsh orders trouble some"],
			["", "Right-click during a mode cancels it and orders"],
			["", "Tactics drills: 10 short missions in New game"]] + _tip_rows()},
	]


## One-time tips (scripts/tips.gd) listed here so they can be read again later.
static func _tip_rows() -> Array:
	var out := []
	for id in preload("res://scripts/tips.gd").TIPS:
		out.append(["", preload("res://scripts/tips.gd").TIPS[id]])
	return out


## The rows as [key label, description, action id] with the keymap resolved. Used by build() and the test.
static func entries() -> Array:
	var out := []
	for sec in sections():
		var list := []
		for r in sec["rows"]:
			if r is String:
				list.append(_from_action(r))
			else:
				list.append([r[0], r[1], ""])
		sec["resolved"] = list
		out.append(sec)
	return out


static func _from_action(id: String) -> Array:
	var row: Array = KeymapScript._row(id)
	if row.is_empty():
		return [id, "UNKNOWN ACTION", id]   # the test catches this
	var key: String = _k(id) if row[1] != 0 else String(TEXT_KEYS.get(id, "-"))
	var desc: String = String(SHORT.get(id, row[2]))
	return [key, desc, id]


## Action ids this panel shows (the test checks every keymap row is among them).
static func covered_ids() -> Array:
	var ids := []
	for sec in entries():
		for r in sec["resolved"]:
			if r[2] != "":
				ids.append(r[2])
	return ids


## Builds the scrolling panel. `mono` is the monospace font the HUD uses; `max_h` caps the height.
static func build(mono: Font, max_h: float, narrow_w: float = 0.0) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	if narrow_w > 0.0:
		# Job change #102 step 4: one wrapping column for the right-panel page (no fixed 2-column width).
		scroll.custom_minimum_size = Vector2(narrow_w, max_h)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.mouse_filter = Control.MOUSE_FILTER_STOP
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = narrow_w
		col.add_theme_constant_override("separation", 4)
		scroll.add_child(col)
		for sec in entries():
			col.add_child(_wrapped(_text(sec["title"], 15, HEAD_COLOR, null, 0.0)))
			for r in sec["resolved"]:
				col.add_child(_wrapped(_text(r[0], 14, KEY_COLOR, mono, 0.0)))
				col.add_child(_wrapped(_text(r[1], 14, TEXT_COLOR, null, 0.0)))
		return scroll
	scroll.custom_minimum_size = Vector2(COL_W * 2.0 + 40.0, max_h)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	scroll.add_child(cols)
	for c in [0, 1]:
		var box := VBoxContainer.new()
		box.custom_minimum_size.x = COL_W
		box.add_theme_constant_override("separation", 6)
		cols.add_child(box)
		for sec in entries():
			if sec["column"] != c:
				continue
			box.add_child(_text(sec["title"], 15, HEAD_COLOR, null, 0.0))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 12)
			grid.add_theme_constant_override("v_separation", 2)
			box.add_child(grid)
			for r in sec["resolved"]:
				grid.add_child(_text(r[0], 14, KEY_COLOR, mono, KEY_W))
				grid.add_child(_text(r[1], 14, TEXT_COLOR, null, DESC_W))
	return scroll


static func _wrapped(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _text(t: String, sz: int, c: Color, font: Font, min_w: float) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if font != null:
		l.add_theme_font_override("font", font)
	l.custom_minimum_size.x = min_w
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
