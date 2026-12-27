# Shardfall - GPL-3.0-or-later
## Job change #97 part 2 (slice a): one table of the hotkeys, grouped by task.
## The Controls screen (pause menu) is generated from it. main.gd `_key` passes keys through translate(), so
## rebinds (saved in user://keybinds.cfg) work with the literal key checks. Rows with key 0 are text-only.


# Job change #97 part 2b: player rebinds. action id -> keycode. Empty = the defaults in ROWS.
# main.gd `_key` passes every key through translate(), so the literal `k == KEY_X` checks keep working:
# a rebound key is turned into the action's default key before those checks run.
static var overrides: Dictionary = {}
static var path := "user://keybinds.cfg"   # tests point this at a scratch file
static var _loaded := false
# Job change #97 part 2c: keyboard rebind UI state for the Controls panel (see panel_key).
static var cursor := 0     # index into rebindable()
static var waiting := ""   # action id waiting for its new key ("" = none)
static var notice := ""    # the last result shown in the panel

# [action id, keycode (0 = text only), label, group]
const ROWS := [
	["esc", KEY_ESCAPE, "cancel mode / autopilot; else the pause menu", "Panels and menu"],
	["quit", 0, "Ctrl+Q or the window X: quit game (unsaved progress: box with Save and quit / Quit without saving / Keep playing)", "Panels and menu"],
	["f1", KEY_F1, "help (this list, short form)", "Panels and menu"],
	["f2", KEY_F2, "collapse / expand the objective box", "Panels and menu"],
	["f4", KEY_F4, "features panel", "Panels and menu"],
	["f5", KEY_F5, "quick save", "Panels and menu"],
	["f8", KEY_F8, "quick load", "Panels and menu"],
	["f9", KEY_F9, "sound mute", "Panels and menu"],
	["f10", KEY_F10, "playtest checklist (works / broken)", "Panels and menu"],
	["f11", KEY_F11, "game recap panel", "Panels and menu"],
	["report", KEY_END, "report a problem: saves a folder in Documents/Shardfall Reports (nothing is sent)", "Panels and menu"],
	["f12", KEY_F12, "alerts: calm list / quiet / old pop-ups", "Panels and menu"],
	["screenshot", KEY_PRINT, "screenshot: saves a PNG in Pictures/Shardfall", "Panels and menu"],
	["movie", KEY_SCROLLLOCK, "record a movie on / off (also Ctrl+Print Screen)", "Panels and menu"],
	["m", KEY_M, "level panel (switches, levels)", "Panels and menu"],
	["rollcall", KEY_SEMICOLON, "roll call: lists the members and jobs of the selected squad (no selection: all squads)", "Orders"],
	["testcard", 0, "Ctrl+T: TEST card, the things to play and check (Pass / Broken); also in the Esc menu and on the title screen", "Panels and menu"],
	["i", KEY_I, "info box on hover (toggle)", "Panels and menu"],
	["overview", KEY_SLASH, "hold to show this keys overview (release hides)", "Panels and menu"],
	["space", KEY_SPACE, "pause / resume", "Time"],
	["t", KEY_T, "slow motion (0.25x) on / off", "Time"],
	["slower", KEY_MINUS, "game speed down: 4x, 2x, 1x, 0.5x", "Time"],
	["faster", KEY_EQUAL, "game speed up: 0.5x, 1x, 2x, 4x", "Time"],
	["f", KEY_F, "attack-move: click a point, fight anything on the way", "Orders"],
	["x", KEY_X, "stop; clears the queued waypoints", "Orders"],
	["comma", KEY_COMMA, "patrol: click points, right-click starts; fights", "Orders"],
	["a", KEY_A, "guard: click a friendly unit or building", "Orders"],
	["g", KEY_G, "hold ground", "Orders"],
	["e", KEY_E, "hunter target: auto, sensor, artillery, harvester, medic", "Orders"],
	["orders", KEY_BRACELEFT, "orders list: { picks a post kind, right-click adds it (Alt = top), Shift+{ clears", "Orders"],
	["orders_end", KEY_BRACERIGHT, "orders list: } picks how the next post ends (never, timer, until clear, until hurt)", "Orders"],
	["j", KEY_J, "hold squad position", "Orders"],
	["k", KEY_K, "squad attack (click)", "Orders"],
	["r", KEY_R, "cycle squad role", "Orders"],
	["p", KEY_P, "doctrine priority", "Orders"],
	["b", KEY_B, "doctrine risk", "Orders"],
	["u", KEY_U, "quartermaster auto on / off", "Orders"],
	["o", KEY_O, "autopilot on / off", "Orders"],
	["enter", KEY_ENTER, "take or hand back the selected squad", "Orders"],
	["y", KEY_Y, "approve the staff proposal", "Orders"],
	["n", KEY_N, "reject the staff proposal", "Orders"],
	["shift_rmb", 0, "Shift + right-click: queue a waypoint", "Orders"],
	["select", 0, "left-drag: select; Tab: centre on selection", "Selection and groups"],
	["selectall", 0, "Ctrl+A: select the whole army (officers on post go back afterwards)", "Selection and groups"],
	["group_set", 0, "1-9 and 0: pick officer 1-10, tap twice to go there", "Selection and groups"],
	["group_add", 0, "Ctrl+1-9: set a group, Shift+1-9: add to it (only when officer keys are off)", "Selection and groups"],
	["group_flags", KEY_C, "group flags on / off", "Selection and groups"],
	["tab", KEY_TAB, "centre the camera on the selection", "Selection and groups"],
	["idle", KEY_PERIOD, "find idle units", "Selection and groups"],
	["camback", KEY_QUOTELEFT, "camera back to where it was before the last jump (again = forth)", "Selection and groups"],
	["squadnext", KEY_PAGEDOWN, "select the next squad and centre on it", "Selection and groups"],
	["squadprev", KEY_PAGEUP, "select the previous squad and centre on it", "Selection and groups"],
	["undo", KEY_BACKSPACE, "undo the last auto-assign", "Selection and groups"],
	["h", KEY_H, "centre on your base", "Camera and building"],
	["f3", KEY_F3, "follow the selection (WASD stops it)", "Camera and building"],
	["scroll", 0, "WASD / arrows / screen edges: scroll; Q / E rotate; wheel zooms", "Camera and building"],
	["rmb_drag", 0, "middle-drag: pan", "Camera and building"],
	["rally", 0, "Barracks / Factory selected + right-click ground: rally point", "Camera and building"],
	["repeat", KEY_BRACKETRIGHT, "repeat the last queued unit in the selected building", "Camera and building"],
	["road", KEY_L, "lay a road (click start and end)", "Camera and building"],
	["ied", KEY_Z, "plant a hidden IED", "Camera and building"],
	["skip", KEY_BRACKETLEFT, "skip to the action (4x until contact; again = stop)", "Time"],
	["away", KEY_F6, "away mode: the staff holds the base (again = summary)", "Camera and building"],
	["truce", KEY_F7, "break the truce", "Camera and building"],
	["policy", KEY_BACKSLASH, "prisoner treatment: poor / fair / good", "Camera and building"],
	["decide", 0, "1-3: answer a campaign decision while its message is open", "Camera and building"],
	["respond", KEY_APOSTROPHE, "reply to a prisoner-treatment claim (cycles the reply)", "Camera and building"],
]


## Human-readable key name ("F5", "Comma", "" for text-only rows).
static func key_name(keycode: int) -> String:
	return "" if keycode == 0 else OS.get_keycode_string(keycode)


## The key an action uses now: the player's rebind, or the default (0 for text-only rows).
static func bound_key(action: String) -> int:
	var row := _row(action)
	if row.is_empty() or row[1] == 0:
		return 0
	return overrides.get(action, row[1])


## Two rows with the same key are a conflict (text-only rows never conflict).
static func conflicts() -> Array:
	var seen := {}
	var out := []
	for r in ROWS:
		var k: int = bound_key(r[0])
		if k == 0:
			continue
		if seen.has(k):
			out.append("%s and %s both use %s" % [seen[k], r[0], key_name(k)])
		else:
			seen[k] = r[0]
	return out


## The Controls screen text: one block per group, the key column padded. The ">" marks the row
## the rebind cursor is on; the last lines explain the keys and show the last notice.
static func text() -> String:
	var lines := ["CONTROLS  (F1 or Esc closes this panel)",
		"Up/Down pick a row, Enter rebinds it, Delete resets the row, Home resets all."]
	var cur: String = rebindable()[cursor] if cursor < rebindable().size() else ""
	var group := ""
	for r in ROWS:
		if r[3] != group:
			group = r[3]
			lines.append("")
			lines.append(group.to_upper())
		var key := key_name(bound_key(r[0])) if r[1] != 0 else "-"
		var mark := "> " if r[0] == cur else "  "
		lines.append("%s%-14s %s" % [mark, key, r[2]])
	lines.append("")
	if waiting != "":
		lines.append("Press the new key for %s (Esc cancels)." % _row(waiting)[2])
	elif notice != "":
		lines.append(notice)
	var c := conflicts()
	if not c.is_empty():
		lines.append("Warning: " + "; ".join(c))
	return "\n".join(lines)


## Job change #97 part 3: the hold-to-show overview. Same rows as text(), but only the bound keys and
## no cursor, so it fits a small box. Groups with no bound key are left out.
static func overview_text() -> String:
	var lines := ["KEYS  (release the key to hide)"]
	var groups := []
	var by_group := {}
	for r in ROWS:
		if r[1] == 0:
			continue
		if not by_group.has(r[3]):
			by_group[r[3]] = []
			groups.append(r[3])
		by_group[r[3]].append("%-12s %s" % [key_name(bound_key(r[0])), r[2]])
	for g in groups:
		lines.append("")
		lines.append(String(g).to_upper())
		lines.append_array(by_group[g])
	return "\n".join(lines)


## Loads the player's rebinds from `path` once (missing file = defaults).
static func load_overrides() -> void:
	_loaded = true
	overrides.clear()
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	for action in cf.get_section_keys("keys"):
		overrides[action] = int(cf.get_value("keys", action, 0))


static func save_overrides() -> void:
	var cf := ConfigFile.new()
	for action in overrides:
		cf.set_value("keys", action, overrides[action])
	cf.save(path)


## Rebinds `action` to `key`. Returns "" on success or a message for the player.
## Esc and F1 stay fixed (they open menus). Text-only rows cannot be rebound.
static func set_binding(action: String, key: int) -> String:
	_loaded = true
	var row := _row(action)
	if row.is_empty() or row[1] == 0:
		return "%s cannot be rebound" % action
	if action == "esc" or action == "f1":
		return "Esc and F1 cannot be rebound"
	for r in ROWS:
		if r[0] != action and r[1] != 0 and bound_key(r[0]) == key:
			return "%s is already used by %s" % [key_name(key), r[2]]
	if key == row[1]:
		overrides.erase(action)
	else:
		overrides[action] = key
	save_overrides()
	return ""


## Back to the defaults (also clears the saved file).
static func reset_bindings() -> void:
	_loaded = true
	overrides.clear()
	save_overrides()


## The pressed key as the rest of the game sees it: a rebound key becomes its action's
## default key; the default key of a rebound action is swallowed (0); other keys pass through.
static func translate(pressed: int) -> int:
	if not _loaded:
		load_overrides()
	if overrides.is_empty():
		return pressed
	for r in ROWS:
		if r[1] != 0 and bound_key(r[0]) == pressed:
			return r[1]
	for r in ROWS:
		if r[1] == pressed and overrides.has(r[0]):
			return 0
	return pressed


static func _row(action: String) -> Array:
	for r in ROWS:
		if r[0] == action:
			return r
	return []


## Rows the player can rebind (text-only rows, Esc and F1 are fixed).
static func rebindable() -> Array:
	var out := []
	for r in ROWS:
		if r[1] != 0 and r[0] != "esc" and r[0] != "f1":
			out.append(r[0])
	return out


## One key while the Controls panel is open. Returns false for Esc (and F1) when nothing is
## waiting, so the caller closes the panel. Every other key is used here, so it cannot act in the game.
static func panel_key(raw: int) -> bool:
	if raw in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
		return true
	var list := rebindable()
	if list.is_empty():
		return false
	if waiting != "":
		if raw == KEY_ESCAPE:
			notice = "Rebind cancelled."
		else:
			var msg := set_binding(waiting, raw)
			notice = msg if msg != "" else "%s now uses %s." % [_row(waiting)[2], key_name(raw)]
		waiting = ""
		return true
	match raw:
		KEY_ESCAPE, KEY_F1:
			return false
		KEY_UP:
			cursor = posmod(cursor - 1, list.size())
		KEY_DOWN:
			cursor = posmod(cursor + 1, list.size())
		KEY_ENTER, KEY_KP_ENTER:
			waiting = list[cursor]
			notice = ""
		KEY_DELETE:
			overrides.erase(list[cursor])
			save_overrides()
			notice = "%s reset to %s." % [_row(list[cursor])[2], key_name(_row(list[cursor])[1])]
		KEY_HOME:
			reset_bindings()
			notice = "All keys reset to the defaults."
	return true
