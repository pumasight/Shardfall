# Shardfall - GPL-3.0-or-later
# SHARDFALL_TEST=groups. Moved out of main.gd (job #189 step 1); behaviour unchanged.
# `main` is the main scene script; its members are reached as main.<name>.
extends "res://scripts/tests/test_base.gd"

const GroupTools = preload("res://scripts/group_tools.gd")

## SHARDFALL_TEST=groups (job change #72): a unit is in one group at a time, Shift adds, a dead unit leaves its
## group, the task text follows the leader's order, and the feature switch is on.
func tick(_delta: float) -> void:
	for u in G.units:
		if u.team == G.PLAYER:
			u.cmd_stop()
	main.groups.clear()
	var ts: Array = []
	for i in 3:
		ts.append(main.spawn_unit("trooper", G.PLAYER, Vector3(18.0 + 2.0 * i, 0.0, 153.0)))
	var r1: String = GroupTools.assign(main.groups, 1, ts, false)
	var set_ok: bool = main.groups.has(1) and main.groups[1].size() == 3 and r1 == "Group 1 set (3 units)"
	GroupTools.assign(main.groups, 2, [ts[0]], false)          # moves unit 0 out of group 1
	var moved_ok: bool = main.groups[1].size() == 2 and main.groups[2].size() == 1 and not main.groups[1].has(ts[0])
	GroupTools.assign(main.groups, 2, [ts[1]], true)           # Shift: add unit 1 to group 2
	var add_ok: bool = main.groups[2].size() == 2 and main.groups[1].size() == 1
	ts[1].cmd_move(Vector3(40.0, 0.0, 153.0))
	var label_ok: bool = GroupTools.label([ts[1]]).begins_with("moving")
	var mixed_ok: bool = GroupTools.label(main.groups[2]) == "mixed orders"
	var feature_ok: bool = G.Features.on("groups_ui")
	ts[2].take_damage(9999.0, "", null)                   # dead unit drops out, its group empties
	GroupTools.prune(main.groups)
	var dead_ok: bool = not main.groups.get(1, []).has(ts[2]) and not main.groups.has(1)
	var ok: bool = set_ok and moved_ok and add_ok and label_ok and mixed_ok and feature_ok and dead_ok
	print("GROUPS72 %s set=%s moved=%s add=%s label=%s mixed=%s feature=%s dead=%s" % ["PASS" if ok else "FAIL", set_ok, moved_ok, add_ok, label_ok, mixed_ok, feature_ok, dead_ok])
	main.get_tree().quit()
