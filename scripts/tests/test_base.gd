# Shardfall - GPL-3.0-or-later
# Base class for SHARDFALL_TEST modes (job #189). One file per mode: scripts/tests/<mode>_test.gd.
# main.gd loads the file whose name matches SHARDFALL_TEST, sets `main` to itself and calls tick(delta) once per frame.
# A test prints PASS or FAIL and calls main.get_tree().quit(). Set falls_through = true in _init() only when the
# test must also run main's default per-mode tail (the old behaviour of a few tests).
extends RefCounted

var main: ShardfallMain         # the main scene script (reach its members as main.<name>)
var falls_through := false     # true: after tick(), main continues with the default tail (see main._test_tick)


func tick(_delta: float) -> void:
	pass
