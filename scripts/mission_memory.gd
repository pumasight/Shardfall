# Shardfall - GPL-3.0-or-later
## Job change #135 (c): each mission remembers its own game speed and panel layout, if the player turned
## "Remember settings per mission" on (F4, default off). Stored in user://mission_settings.cfg, never in the sim.
extends RefCounted

static var path := "user://mission_settings.cfg"   # tests point this at a scratch file


static func get_for(level_id: int) -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(path) != OK or not cf.has_section(str(level_id)):
		return {}
	return {"speed": float(cf.get_value(str(level_id), "speed", 1.0)), "layout": str(cf.get_value(str(level_id), "layout", ""))}


static func put_for(level_id: int, speed: float, layout: String) -> void:
	var cf := ConfigFile.new()
	cf.load(path)   # keep the other missions (a missing file is fine)
	cf.set_value(str(level_id), "speed", speed)
	cf.set_value(str(level_id), "layout", layout)
	cf.save(path)
