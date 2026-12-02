# Shardfall - GPL-3.0-or-later
extends RefCounted
## Sky and light visuals (Job change #81, step 3).
## Only lights, sky colours and fog are changed here. The simulation never reads these values,
## so the same seed gives the same game with or without this file.
## main.gd calls update() about twice a second (never in headless test runs).

const Daynight = preload("res://scripts/daynight.gd")
const Weather = preload("res://scripts/weather.gd")

const DAY_SUN := 1.3
const NIGHT_SUN := 0.25
const DAY_SUN_COL := Color(1.0, 0.96, 0.88)
const NIGHT_SUN_COL := Color(0.55, 0.65, 0.9)
const DAY_AMBIENT := 0.7
const NIGHT_AMBIENT := 0.35
const DAY_TOP := Color(0.3, 0.45, 0.68)
const NIGHT_TOP := Color(0.04, 0.06, 0.14)
const DAY_HORIZON := Color(0.72, 0.7, 0.64)
const NIGHT_HORIZON := Color(0.12, 0.14, 0.24)
const DAY_FOG_COL := Color(0.72, 0.7, 0.64)
const DAY_FOG := 0.0015
const FOG_CAP := 0.012            # keep the screen readable even in heavy fog
const GREY := Color(0.55, 0.56, 0.58)


## Set the sky, fog and sun for the current time of day and weather.
static func update(env: Environment, sun: DirectionalLight3D) -> void:
	var night := 0.0
	if G.Features.on("daynight"):
		night = Daynight.night_amount()
	var state: int = Weather.state if Weather.on() else Weather.CLEAR
	# grey: how much the weather washes the colours out (0 = none); fog_mult: fog thickening.
	var grey := 0.0
	var fog_mult := 1.0
	match state:
		Weather.RAIN:
			grey = 0.3
			fog_mult = 2.0
		Weather.HEAVY_FOG:
			# Job change #101: was grey 0.8 / fog_mult 7 (density 0.0105, whole screen flat grey).
			# Lighter now, so units and buildings stay readable at game zoom.
			grey = 0.5
			fog_mult = 2.5
		Weather.STORM:
			grey = 0.5
			fog_mult = 3.0

	var sky := env.sky.sky_material as ProceduralSkyMaterial
	if sky != null:
		sky.sky_top_color = _mix(DAY_TOP, NIGHT_TOP, night).lerp(GREY, grey * 0.5)
		sky.sky_horizon_color = _mix(DAY_HORIZON, NIGHT_HORIZON, night).lerp(GREY, grey)
	env.ambient_light_energy = lerpf(DAY_AMBIENT, NIGHT_AMBIENT, night)
	env.fog_light_color = DAY_FOG_COL.lerp(GREY, grey)
	env.fog_density = minf(DAY_FOG * fog_mult * lerpf(1.0, 1.5, night), FOG_CAP)
	if sun != null:
		sun.light_energy = lerpf(DAY_SUN, NIGHT_SUN, night) * (1.0 - 0.4 * grey)
		sun.light_color = _mix(DAY_SUN_COL, NIGHT_SUN_COL, night)


static func _mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, t)
