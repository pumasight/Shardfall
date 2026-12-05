# Shardfall - GPL-3.0-or-later
## Job change #135 (c): each mission remembers its own game speed and panel layout, if the player turned
## "Remember settings per mission" on (F4, default off). Stored in user://mission_settings.cfg, never in the sim.
extends RefCounted

const DEFAULT_PATH := "user://mission_settings.cfg"
static var path := DEFAULT_PATH   # tests point this at a scratch file


static func get_for(level_id: int) -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(path) != OK or not cf.has_section(str(level_id)):
		return {}
	return {"speed": float(cf.get_value(str(level_id), "speed", 1.0)), "layout": str(cf.get_value(str(level_id), "layout", ""))}


## #143: the skirmish map choice, kept with the Sandbox (mission 0) settings. Missing = desert / both.
static func get_map() -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return {}
	return {"kind": str(cf.get_value("0", "map_kind", "desert")), "crossing": str(cf.get_value("0", "map_crossing", "both"))}


static func put_map(kind: String, crossing: String) -> void:
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("0", "map_kind", kind)
	cf.set_value("0", "map_crossing", crossing)
	cf.save(path)


static func put_for(level_id: int, speed: float, layout: String) -> void:
	var cf := ConfigFile.new()
	cf.load(path)   # keep the other missions (a missing file is fine)
	cf.set_value(str(level_id), "speed", speed)
	cf.set_value(str(level_id), "layout", layout)
	cf.save(path)


## #147: the mission "New game" starts. Always remembered (it is one number), default = the first mission.
static func get_last(default_id: int = 1) -> int:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return default_id
	return int(cf.get_value("last", "id", default_id))


static func put_last(level_id: int) -> void:
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("last", "id", level_id)
	cf.save(path)


## #149: a mission's map override ("" = its own map). Always remembered (tiny, no sim effect).
static func get_picks() -> Dictionary:
	var cf := ConfigFile.new()
	var out := {}
	if cf.load(path) != OK:
		return out
	for sec in cf.get_sections():
		if sec.is_valid_int() and int(sec) > 0 and cf.has_section_key(sec, "map_pick"):
			out[int(sec)] = str(cf.get_value(sec, "map_pick", ""))
	return out


static func put_pick(level_id: int, kind: String) -> void:
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value(str(level_id), "map_pick", kind)
	cf.save(path)
