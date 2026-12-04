# Shardfall - GPL-3.0-or-later
extends RefCounted
## Sky and light visuals (Job change #81, step 3).
## Only lights, sky colours and fog are changed here. The simulation never reads these values,
## so the same seed gives the same game with or without this file.
## main.gd calls update() about 10 times a second (never in headless test runs).
## Job change #109: the sun sinks and turns gold/orange at dusk, weather blends in over ~25 s.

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
const SUN_ELEV_DAY := -52.0       # sun pitch in degrees at noon
const SUN_ELEV_LOW := -14.0       # lowest point, in the middle of dusk/dawn (long shadows)
const SUN_GOLD := Color(1.0, 0.8, 0.5)
const SUN_ORANGE := Color(1.0, 0.5, 0.25)
const TWILIGHT_HORIZON := Color(0.85, 0.45, 0.25)
const WEATHER_BLEND := 8.0        # smoothing time constant, seconds (settles in about 25 s)

static var _grey := 0.0           # current (smoothed) weather values
static var _fog_mult := 1.0
static var _blend_ready := false


## Set the sky, fog and sun for the current time of day and weather.
## dt < 0 snaps the weather values at once (first call, tests); dt >= 0 blends toward them.
static func update(env: Environment, sun: DirectionalLight3D, dt: float = -1.0) -> void:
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

	if dt < 0.0 or not _blend_ready:
		_grey = grey
		_fog_mult = fog_mult
		_blend_ready = true
	else:
		var k := 1.0 - exp(-dt / WEATHER_BLEND)
		_grey = lerpf(_grey, grey, k)
		_fog_mult = lerpf(_fog_mult, fog_mult, k)
	grey = _grey
	fog_mult = _fog_mult
	var twi := sin(PI * night)        # 0 in day and night, 1 in the middle of dusk/dawn

	var sky := env.sky.sky_material as ProceduralSkyMaterial
	if sky != null:
		sky.sky_top_color = _mix(DAY_TOP, NIGHT_TOP, night).lerp(GREY, grey * 0.5)
		sky.sky_horizon_color = _mix(DAY_HORIZON, NIGHT_HORIZON, night).lerp(TWILIGHT_HORIZON, twi * 0.6).lerp(GREY, grey)
	var pano := env.sky.sky_material as PanoramaSkyMaterial
	if pano != null:   # art look "new": dim the photo sky at night and in bad weather
		pano.energy_multiplier = lerpf(1.0, 0.12, night) * (1.0 - 0.45 * grey)
	env.ambient_light_energy = lerpf(DAY_AMBIENT, NIGHT_AMBIENT, night)
	env.fog_light_color = DAY_FOG_COL.lerp(GREY, grey)
	env.fog_density = minf(DAY_FOG * fog_mult * lerpf(1.0, 1.5, night), FOG_CAP)
	if sun != null:
		sun.light_energy = lerpf(DAY_SUN, NIGHT_SUN, night) * (1.0 - 0.4 * grey)
		sun.light_color = _sun_color(night)
		sun.rotation_degrees.x = SUN_ELEV_DAY + (SUN_ELEV_LOW - SUN_ELEV_DAY) * twi


static func _mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, t)


## Day white -> gold -> orange -> night blue as `night` goes 0 -> 1 (reversed automatically at dawn).
static func _sun_color(night: float) -> Color:
	if night < 0.4:
		return DAY_SUN_COL.lerp(SUN_GOLD, night / 0.4)
	if night < 0.75:
		return SUN_GOLD.lerp(SUN_ORANGE, (night - 0.4) / 0.35)
	return SUN_ORANGE.lerp(NIGHT_SUN_COL, (night - 0.75) / 0.25)
