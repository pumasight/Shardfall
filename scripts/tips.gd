# Shardfall - GPL-3.0-or-later
## Job visual #156 (2): one-line contextual tips that show once and never again (remembered in user://tips.cfg).
## Display only: reads the game state once a second, never changes it. F4 switch "contextual_tips".
extends RefCounted

static var path := "user://tips.cfg"   # tests point this at a scratch file
static var _seen: Dictionary = {}
static var _loaded := false

## id -> text. The same list is shown in the F1 help (section TIPS).
const TIPS := {
	"harvester": "Right-click crystals to send a harvester mining",
	"low_power": "Low power slows building: add a power plant",
	"wounded": "Hurt vehicles repair at the War Factory",
	"rich": "Credits piling up? Queue more units",
}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(path) == OK:
		for k in cf.get_section_keys("seen"):
			_seen[k] = true


static func seen(id: String) -> bool:
	_load()
	return _seen.has(id)


static func mark(id: String) -> void:
	_load()
	_seen[id] = true
	var cf := ConfigFile.new()
	for k in _seen:
		cf.set_value("seen", k, true)
	cf.save(path)


## Forget everything (tests).
static func reset() -> void:
	_seen.clear()
	_loaded = true


## Which tip (if any) applies now. Pure function of the game state so the test can call it.
static func pick(g, selected: Array) -> String:
	for u in selected:
		if is_instance_valid(u) and u.alive and u.kind == "harvester" and not seen("harvester"):
			return "harvester"
	if g.power_used(0) > g.power_made(0) and g.power_used(0) > 0 and not seen("low_power"):
		return "low_power"
	if not seen("wounded"):
		for u in g.units:
			if u.team == 0 and u.alive and u.hp < 0.4 * u.max_hp:
				return "wounded"
	if g.time > 120.0 and g.money[0] > 2000 and not seen("rich"):
		return "rich"
	return ""


## Called about once a second from the main loop. Shows the first matching tip as a message.
static func tick(g, selected: Array) -> void:
	var id := pick(g, selected)
	if id == "":
		return
	mark(id)
	if g.hud != null:
		g.hud.message("Tip: " + TIPS[id], Color(0.55, 0.9, 1.0))
