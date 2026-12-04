# Shardfall - GPL-3.0-or-later
## Job change #135 (b): "Skip to the action". Runs the game at 4x until something needs the player, then drops back to
## the speed it had. Pure decision maths here; main.gd owns the clock. DISPLAY/TIME ONLY: it only changes G.sim_speed
## through the normal speed selector (#133), so replays stay identical.
extends RefCounted

const FAST := 4.0

var on := false
var prev_speed := 1.0
var alerts0 := 0
var hits0 := 0
var orders0 := 0


func start(speed: float, alerts: int, hits: int, orders: int) -> void:
	on = true
	prev_speed = speed if speed < FAST else 1.0   # never "restore" to 4x
	alerts0 = alerts
	hits0 = hits
	orders0 = orders


## "" = keep skipping, else the plain-English reason to stop.
func stop_reason(alerts: int, hits: int, orders: int, enemy_seen: bool) -> String:
	if hits != hits0:
		return "your units are under fire"
	if alerts != alerts0:
		return "an alert came in"
	if orders != orders0:
		return "you gave an order"
	if enemy_seen:
		return "an enemy is in sight"
	return ""
