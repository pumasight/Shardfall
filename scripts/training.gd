# Shardfall - GPL-3.0-or-later
## The campaign missions are the training: a new player is offered L1 only, each win opens the next one, and once
## every mission has been won the menu has no limits (Skirmish included). Testing mode (F4 / mission page) opens everything.
## "Won" comes from scores.json, which Scoreboard.save_best writes only when a mission is won (it keeps a "time").
extends RefCounted
const LevelsScript = preload("res://scripts/levels.gd")


static func won(level_id: int) -> bool:
	var all: Dictionary = G.Features._read(G.Features.dir + "scores.json", {})
	return all.get(str(level_id), {}).has("time")


static func complete() -> bool:
	for id in LevelsScript.ids():
		if not won(int(id)):
			return false
	return true


static func open_all() -> bool:
	return G.Features.testing() or complete()


## Level 0 is Skirmish (Sandbox): offered after training. Level N opens when N-1 was won.
static func available(level_id: int) -> bool:
	if open_all() or level_id >= 101:   # tactics drills (#182) are never locked
		return true
	if level_id <= 0:
		return false
	var ids: Array = LevelsScript.ids()
	ids.sort()
	var i := ids.find(level_id)
	return i == 0 or (i > 0 and won(int(ids[i - 1])))


static func why_locked(level_id: int) -> String:
	if level_id <= 0:
		return "Skirmish opens after you have finished the training missions."
	var ids: Array = LevelsScript.ids()
	ids.sort()
	var i := ids.find(level_id)
	return "Win mission L%d first (the training missions come in order). Testing mode opens everything." % int(ids[maxi(i - 1, 0)])


## The first mission not yet won while training is unfinished, else -1.
static func next_unwon() -> int:
	if open_all():
		return -1
	var ids: Array = LevelsScript.ids()
	ids.sort()
	for lid in ids:
		if not won(int(lid)):
			return int(lid)
	return -1
