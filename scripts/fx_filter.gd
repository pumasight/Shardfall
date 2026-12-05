# Shardfall - GPL-3.0-or-later
# Helpers for the F4 options page: live search and remembered folded groups (#132).
# Kept apart from hud.gd so the matching rule and the saved state are easy to test.
extends RefCounted

const FOLD_FILE := "user://fx_folds.cfg"

## Group headings in page order. Every option row goes under one of these.
const GROUPS := ["Pinned", "Display", "Panels and layouts", "Gameplay helpers"]

## True when every word of the query appears in the haystack (case-insensitive). Empty query matches all.
static func matches(query: String, hay: String) -> bool:
	var h := hay.to_lower()
	for w in query.strip_edges().to_lower().split(" ", false):
		if not h.contains(w):
			return false
	return true


static func load_folds() -> Dictionary:
	var cf := ConfigFile.new()
	var out := {}
	if cf.load(FOLD_FILE) == OK and cf.has_section("folded"):
		for g in cf.get_section_keys("folded"):
			out[g] = bool(cf.get_value("folded", g, false))
	return out


static func save_folds(folds: Dictionary) -> void:
	var cf := ConfigFile.new()
	for g in folds:
		cf.set_value("folded", g, folds[g])
	cf.save(FOLD_FILE)


## "Show explanations" header switch for the F4 page (default on), kept in the same small file.
static func load_show_help() -> bool:
	var cf := ConfigFile.new()
	if cf.load(FOLD_FILE) == OK:
		return bool(cf.get_value("page", "show_help", true))
	return true


static func save_show_help(v: bool) -> void:
	var cf := ConfigFile.new()
	cf.load(FOLD_FILE)   # keep the folded groups
	cf.set_value("page", "show_help", v)
	cf.save(FOLD_FILE)


## Tab on the F4 page ("" = All). Tabs just pick which group shows; a search still looks at every group.
const TABS := [["", "All"], ["Pinned", "Pinned"], ["Display", "Display"], ["Panels and layouts", "Panels"], ["Gameplay helpers", "Gameplay"]]


static func load_tab() -> String:
	var cf := ConfigFile.new()
	if cf.load(FOLD_FILE) == OK:
		var t := str(cf.get_value("page", "tab", ""))
		for x in TABS:
			if x[0] == t:
				return t
	return ""


static func save_tab(t: String) -> void:
	var cf := ConfigFile.new()
	cf.load(FOLD_FILE)
	cf.set_value("page", "tab", t)
	cf.save(FOLD_FILE)
