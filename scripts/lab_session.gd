# Shardfall - GPL-3.0-or-later
extends Node
## Playtest Lab session (#124): the windowed lab (SHARDFALL_LAB=1) and the headless test (SHARDFALL_TEST=lab).
## Keys in the lab: Enter set up the scene, 1 good, 2 needs work, 3 broken, N next, B back, Tab Quick check / Full list,
## T type a note (Enter saves it), Esc closes the lab (writes PROVING.md). The lab is a calm sandbox: the enemy AI
## is frozen and money is unlimited. It never touches saved games, features.json or real settings.

const LabScript = preload("res://scripts/lab.gd")
const Scenes = preload("res://scripts/lab_scenes.gd")
const LAB_TITLE := "Shardfall Playtest Lab"

var main
var lab
var full_view := false
var index := 0
var label: Label
var note_edit: LineEdit
var centre := Vector3.ZERO
var save_dir := "user://"


## Starts the windowed lab inside the running game scene `m`.
static func start(m, save_dir: String = "user://"):
	var s = (load("res://scripts/lab_session.gd") as GDScript).new()
	s.main = m
	s.save_dir = save_dir
	m.add_child(s)
	s._open()
	return s


func _open() -> void:
	lab = LabScript.new()
	lab.dir = save_dir
	lab.load_results()
	lab.spawn = Callable(main, "spawn_unit")
	lab.spawn_building = func(kind, team, c): return main.spawn_building(kind, team, c, true)
	var title := OS.get_environment("SHARDFALL_LAB_TITLE")   # tests set "TEST - ..."
	DisplayServer.window_set_title(title if title != "" else LAB_TITLE)
	G.money[0] = 99999
	G.money[1] = 0
	if main.ai != null:
		main.ai.think = 1.0e9
	var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
	centre = (hq.position if hq != null else Vector3(30.0, 0.0, 120.0)) + Vector3(34.0, 0.0, -24.0)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	label = Label.new()
	label.position = Vector2(20, 120)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
	note_edit = LineEdit.new()
	note_edit.position = Vector2(20, 520)
	note_edit.custom_minimum_size = Vector2(520, 0)
	note_edit.placeholder_text = "note, Enter saves"
	note_edit.visible = false
	note_edit.text_submitted.connect(_note_done)
	layer.add_child(note_edit)
	_goto(0)


func _list() -> Array:
	return Scenes.all() if full_view else lab.quick_list()


func _dot(scene: Dictionary) -> String:
	match lab.state_of(scene):
		"good": return "[green]"
		"needs": return "[amber]"
		"broken": return "[RED]"
		"changed": return "[older]"
	return "[new]"


func _goto(i: int) -> void:
	var l: Array = _list()
	index = clampi(i, 0, maxi(0, l.size() - 1))
	_refresh()
	if not l.is_empty():
		_set_up(l[index])


func _set_up(scene: Dictionary) -> void:
	lab.setup_scene(scene, centre)
	main.cam.position = centre
	main.cam.dist = 45.0
	main.cam._apply()


func _refresh() -> void:
	var l: Array = _list()
	var t := "PLAYTEST LAB - %s (%d)   Tab: switch view\n\n" % ["FULL LIST" if full_view else "QUICK CHECK", l.size()]
	if l.is_empty():
		t += "Nothing new to check. Everything is rated on its current build.\n"
	else:
		var s: Dictionary = l[index]
		t += "%d/%d  %s  %s\nLook for: %s\n\n" % [index + 1, l.size(), _dot(s), s.title, s.look]
		var r: Dictionary = lab.results.get(s.id, {})
		if str(r.get("note", "")) != "":
			t += "Note: %s\n" % r.note
	t += "\nEnter set up again   1 good   2 needs work   3 broken   N next   B back   T note   Esc close"
	label.text = t


func _note_done(text: String) -> void:
	var l: Array = _list()
	if not l.is_empty():
		var s: Dictionary = l[index]
		var r: Dictionary = lab.results.get(s.id, {})
		lab.rate(s.id, r.get("rating", "good"), text)
		lab.save()
	note_edit.visible = false
	note_edit.release_focus()
	_refresh()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or note_edit.visible:
		return
	var l: Array = _list()
	var k: int = ev.keycode
	if k == KEY_TAB:
		full_view = not full_view
		_goto(0)
	elif k == KEY_ENTER or k == KEY_KP_ENTER:
		if not l.is_empty():
			_set_up(l[index])
	elif k == KEY_1 or k == KEY_2 or k == KEY_3:
		if not l.is_empty():
			var s: Dictionary = l[index]
			lab.rate(s.id, LabScript.RATINGS[k - KEY_1], lab.results.get(s.id, {}).get("note", ""))
			lab.save()
			if not full_view:
				l = _list()
			_goto(index if full_view else mini(index, maxi(0, l.size() - 1)))
			if full_view:
				_goto(index + 1)
	elif k == KEY_N:
		_goto(index + 1)
	elif k == KEY_B:
		_goto(index - 1)
	elif k == KEY_T and not l.is_empty():
		note_edit.text = ""
		note_edit.visible = true
		note_edit.grab_focus.call_deferred()
		get_viewport().set_input_as_handled()
	elif k == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	lab.save()
	lab.export_md()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and lab != null:
		lab.save()
		lab.export_md()


## SHARDFALL_TEST=lab: every scene builds without a window and spawns what it says; the save/export round trip and the
## "changed since rated" logic work. Prints LAB PASS/FAIL.
static func run_test(m) -> void:
	var lab = LabScript.new()
	lab.dir = "user://lab_test"
	lab.results = {}
	lab.spawn = Callable(m, "spawn_unit")
	lab.spawn_building = func(kind, team, c): return m.spawn_building(kind, team, c, true)
	var problems: Array = lab.validate()
	var centre := Vector3(60.0, 0.0, 90.0)
	var spawn_ok := true
	var first_scene: Dictionary = Scenes.SCENES[0]
	for s in Scenes.all():
		var made: Array = lab.setup_scene(s, centre)
		var want: int = s.setup.get("units", []).size() + s.setup.get("buildings", []).size()
		var kinds_ok := made.size() == want
		for n in made:
			if n == null or not is_instance_valid(n):
				kinds_ok = false
		for key in s.setup.get("hurt", {}):
			if kinds_ok and made[int(key)].hp >= made[int(key)].max_hp * 0.99:
				kinds_ok = false
		if not kinds_ok:
			problems.append("scene %s spawned %d of %d" % [s.id, made.size(), want])
			spawn_ok = false
	var n_units := G.units.size()
	lab.clear_scene()
	var clear_ok: bool = lab.spawned.is_empty()
	# Rating, save/load and export.
	var quick0: int = lab.quick_list().size()
	lab.rate("inf_trooper", "good", "")
	lab.rate("veh_tank", "needs", "turns too slowly")
	lab.rate("sup_medic", "broken", "no pulse")
	lab.save()
	var q = LabScript.new()
	q.dir = "user://lab_test"
	q.load_results()
	var trip_ok: bool = q.results.get("veh_tank", {}).get("note", "") == "turns too slowly" and q.state_of(first_scene) == "good"
	var path: String = q.export_md("user://lab_test/PROVING.md")
	var text: String = FileAccess.get_file_as_string(path) if path != "" else ""
	var export_ok: bool = text.contains("BROKEN: Medic") and text.contains("NEEDS: Battle Tank") and text.contains("turns too slowly") and text.contains("| not tried |")
	var broken_first: bool = text.find("BROKEN:") < text.find("NEEDS:") and text.find("BROKEN:") > 0
	# Skip logic: good on this rev leaves the quick list, a changed rev brings it back to the front.
	var quick1: Array = q.quick_list()
	var skip_ok: bool = quick1.size() == mini(LabScript.QUICK_MAX, Scenes.SCENES.size() - 3) and not quick1.any(func(s): return s.id in ["inf_trooper", "veh_tank", "sup_medic"])
	q.results["inf_trooper"]["rev"] = "older"
	var changed_ok: bool = q.state_of(first_scene) == "changed" and q.quick_list()[0].id == "inf_trooper"
	var count_ok: bool = quick0 == mini(LabScript.QUICK_MAX, Scenes.SCENES.size()) and Scenes.SCENES.size() >= 9
	# The windowed lab driven by key events (no real window needed), saving to a test folder.
	DirAccess.remove_absolute("user://lab_ui/proving.json")
	var ui = start(m, "user://lab_ui")
	var shown: int = ui.lab.quick_list().size()
	ui._unhandled_key_input(_key(KEY_ENTER))
	var set_ok: bool = ui.lab.spawned.size() == Scenes.SCENES[0].setup.units.size()
	ui._unhandled_key_input(_key(KEY_1))
	var rated_ok: bool = ui.lab.results.has(Scenes.SCENES[0].id) and ui.lab.quick_list().size() == mini(LabScript.QUICK_MAX, Scenes.SCENES.size() - 1)
	ui._unhandled_key_input(_key(KEY_2))
	ui._unhandled_key_input(_key(KEY_TAB))
	var full_ok: bool = ui.full_view and ui._list().size() == Scenes.all().size()
	ui._unhandled_key_input(_key(KEY_N))
	ui._unhandled_key_input(_key(KEY_3))
	ui._note_done("looks odd")
	ui.lab.save()
	var ui_saved := FileAccess.file_exists("user://lab_ui/proving.json")
	var ui_ok: bool = set_ok and rated_ok and full_ok and ui_saved and ui.lab.results.size() == 3 and ui.lab.results.get("veh_buggy", {}).get("note", "") == "looks odd" and ui.lab.results["inf_rocket"].rating == "broken" and ui.label.text.find("PLAYTEST LAB") == 0
	if not ui_ok:
		problems.append("ui set=%s rated=%s full=%s saved=%s n=%d" % [set_ok, rated_ok, full_ok, ui_saved, ui.lab.results.size()])
	# Cards (step 2): one per unit and building kind, unrated ones stay out of the Quick check, a changed stat brings one back.
	var cards: Array = Scenes.all().slice(Scenes.SCENES.size())
	var cards_ok: bool = cards.size() == G.UNITS.size() + G.BUILDINGS.size() and cards.all(func(c): return c.card and c.look.contains("hp"))
	var qc := LabScript.new()
	qc.dir = "user://lab_test_cards"
	qc.results = {}
	var quick_no_cards: bool = qc.quick_list().all(func(c): return not c.get("card", false))
	qc.rate(cards[0].id, "good", "")
	qc.results[cards[0].id]["rev"] = "old numbers"
	var card_back: bool = qc.quick_list()[0].id == cards[0].id
	cards_ok = cards_ok and quick_no_cards and card_back
	if not cards_ok:
		problems.append("cards n=%d no_cards_in_quick=%s changed_back=%s" % [cards.size(), quick_no_cards, card_back])
	var ok: bool = cards_ok and ui_ok and problems.is_empty() and spawn_ok and clear_ok and trip_ok and export_ok and broken_first and skip_ok and changed_ok and count_ok
	print("LAB %s scenes=%d ui=%s spawn=%s clear=%s roundtrip=%s export=%s worst_first=%s skip=%s changed=%s quick=%s units=%d %s" % [
		"PASS" if ok else "FAIL", Scenes.all().size(), ui_ok, spawn_ok, clear_ok, trip_ok, export_ok, broken_first, skip_ok, changed_ok, count_ok, n_units, "; ".join(problems)])
	m.get_tree().quit(0 if ok else 1)


static func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e
