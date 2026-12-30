extends Node2D
## Visual-only weather cycle. Never touches physics, score, timer or global RNG.
## Campaign retains its weather cycle. Endless mixes clear/cloud/rain/snow/wind
## continuously over time; biome texture swaps are owned by the main scene.
const CYCLE_SECONDS := 50.0
const CLEAR_SKY := Color(1, 1, 1)
const CLOUDY_SKY := Color(0.78, 0.84, 0.91)
const RAIN_SKY := Color(0.63, 0.71, 0.82)
const CLEAR_CLOUD := Color(1, 1, 1, 1)
const CLOUDY_CLOUD := Color(0.71, 0.77, 0.86, 1)
const RAIN_CLOUD := Color(0.52, 0.60, 0.71, 1)
const DROP_COUNT := 72
const SNOW_COUNT := 44
const WIND_COUNT := 24
const WEATHER_BLEND_SECONDS := 2.5
const ENDLESS_NAMES := ["Ясно", "Облачно", "Дождь", "Снег", "Ветер"]
# x: cloud amount, y: rain, z: snow, w: wind. Transition from the
# current mix, not the previous target; repeated requests never flash.
const ENDLESS_MOODS := [
	Vector4(0, 0, 0, 0), Vector4(0.38, 0, 0, 0),
	Vector4(0.70, 1.0, 0, 0.25), Vector4(0.45, 0, 1.0, 0.08),
	Vector4(0.26, 0, 0, 1.0)
]

const VIEW_SIZE := Vector2(480, 270)

var elapsed := 0.0
var rain_strength := 0.0
var snow_strength := 0.0
var wind_strength := 0.0
var endless_mode := false
var endless_district := 1
var endless_mood := 0
var _blend_elapsed := 0.0
var _blend_from := Vector4.ZERO
var _blend_target := Vector4.ZERO
var _blend_current := Vector4.ZERO
var _motion_time := 0.0
var weather_name := "Ясно"
var chapter := -1
var reduced_motion := false
var _drops := PackedVector2Array()
var _rates := PackedFloat32Array()
var _snow := PackedVector2Array()
var _snow_rates := PackedFloat32Array()
var _wind := PackedVector2Array()
var _wind_rates := PackedFloat32Array()

@onready var sky: Sprite2D = $"../../ParallaxBackground/SkyLayer/Sky"
@onready var sun: Sprite2D = $"../../ParallaxBackground/SkyLayer/Sun"
@onready var storm: Sprite2D = $"../../ParallaxBackground/StormCloudsLayer/Clouds"
@onready var clouds: Sprite2D = $"../../ParallaxBackground/CloudsLayer/Clouds"
@onready var high_clouds: Sprite2D = $"../../ParallaxBackground/HighCloudsLayer/Clouds"
@onready var hills: Sprite2D = $"../../ParallaxBackground/HillsLayer/Hills"
@onready var near: Sprite2D = $"../../ParallaxBackground/NearLayer/Near"
@onready var ground: Sprite2D = $"../../ParallaxBackground/GroundLayer/Ground"
@onready var label: Label = $"../../UI/WeatherLabel"


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13029
	for i in range(DROP_COUNT):
		_drops.append(Vector2(rng.randf_range(0, VIEW_SIZE.x), rng.randf_range(0, VIEW_SIZE.y)))
		_rates.append(rng.randf_range(115, 185))
	for i in range(SNOW_COUNT):
		_snow.append(Vector2(rng.randf_range(0, VIEW_SIZE.x), rng.randf_range(0, VIEW_SIZE.y)))
		_snow_rates.append(rng.randf_range(12, 35))
	for i in range(WIND_COUNT):
		_wind.append(Vector2(rng.randf_range(0, VIEW_SIZE.x), rng.randf_range(32, 224)))
		_wind_rates.append(rng.randf_range(52, 115))
	apply_time(0.0)


func configure(route: int, reduce_motion: bool) -> void:
	endless_mode = false
	snow_strength = 0.0
	wind_strength = 0.0
	chapter = route
	reduced_motion = reduce_motion
	# Distinct weather moods, without impacting collision or speed.
	var starts: Array[float] = [0.0, 15.0, 30.0, 0.0, 0.0, 18.0, 33.0, 0.0]
	apply_time(starts[route] if route >= 0 and route < starts.size() else 0.0)
	var district_wind := 1.5 if route in [2, 6] else 1.0
	for i in range(3):
		var cloud: Sprite2D = [storm, clouds, high_clouds][i]
		cloud.set_process(not reduced_motion)
		cloud.set("scroll_speed", 0.0 if reduced_motion else float([4.3, 5.8, 3.0][i]) * district_wind)
	var decor := get_parent().get_node_or_null("DistrictDecor") as CanvasItem
	if decor != null:
		decor.modulate.a = 1.0


func configure_endless(district: int, mood: int, reduce_motion: bool) -> void:
	var was_endless := endless_mode
	endless_mode = true
	endless_district = clampi(district, 1, 10)
	endless_mood = clampi(mood, 0, ENDLESS_NAMES.size() - 1)
	chapter = endless_district - 1
	reduced_motion = reduce_motion
	_blend_from = _blend_current
	_blend_target = ENDLESS_MOODS[endless_mood]
	_blend_elapsed = 0.0 if was_endless else WEATHER_BLEND_SECONDS
	weather_name = ENDLESS_NAMES[endless_mood]
	for cloud in [storm, clouds, high_clouds]:
		cloud.set_process(not reduced_motion)
	_update_endless(0.0)


func _update_endless(delta: float) -> void:
	_blend_elapsed = minf(_blend_elapsed + delta, WEATHER_BLEND_SECONDS)
	var t := smoothstep(0.0, WEATHER_BLEND_SECONDS, _blend_elapsed)
	_blend_current = _blend_from.lerp(_blend_target, t)
	rain_strength = _blend_current.y
	snow_strength = _blend_current.z
	wind_strength = _blend_current.w
	var darkness := _blend_current.x
	# A cold blue attenuation, not a sudden flashing white overlay.
	var sky_color := CLEAR_SKY.lerp(CLOUDY_SKY, darkness)
	sky_color = sky_color.lerp(RAIN_SKY, rain_strength * 0.68)
	sky_color = sky_color.lerp(Color(0.77, 0.88, 0.99), snow_strength * 0.65)
	var cloud_color := CLEAR_CLOUD.lerp(CLOUDY_CLOUD, darkness)
	cloud_color = cloud_color.lerp(RAIN_CLOUD, rain_strength * 0.66)
	cloud_color = cloud_color.lerp(Color(0.87, 0.94, 1.0), snow_strength * 0.70)
	if endless_district in [4, 8]:
		# The evening textures remain visibly evening in every weather.
		sky_color *= Color(1.0, 0.94, 0.91)
		cloud_color *= Color(1.0, 0.92, 0.90)
	_apply_visuals(sky_color, cloud_color, darkness)
	# Speeds obey reduced motion, including a gusty weather transition.
	var district_wind := 1.5 if endless_district in [3, 7, 10] else 1.0
	var gust := 1.0 + wind_strength * 2.8 + rain_strength * 0.35
	var rates := [4.3, 5.8, 3.0]
	for i in range(3):
		var layer: Sprite2D = [storm, clouds, high_clouds][i]
		layer.set("scroll_speed", 0.0 if reduced_motion else float(rates[i]) * district_wind * gust)
	var decor := get_parent().get_node_or_null("DistrictDecor") as CanvasItem
	if decor != null:
		# Petals/mist/fireflies yield softly to snow or rain, without doubling
		# the decorative particle count at full intensity.
		decor.modulate.a = 1.0 - maxf(snow_strength, maxf(rain_strength * 0.85, wind_strength * 0.70))


func _process(delta: float) -> void:
	_motion_time += delta
	if endless_mode:
		_update_endless(delta)
	else:
		apply_time(elapsed + delta)
	if not reduced_motion:
		if rain_strength > 0.001:
			for i in range(_drops.size()):
				var p: Vector2 = _drops[i]
				p += Vector2(-30.0 - wind_strength * 52.0, _rates[i]) * delta
				p.x = fposmod(p.x, VIEW_SIZE.x)
				p.y = fposmod(p.y, VIEW_SIZE.y)
				_drops[i] = p
		if snow_strength > 0.001:
			for i in range(_snow.size()):
				var p: Vector2 = _snow[i]
				var sway := sin(_motion_time * 1.25 + float(i) * 1.7) * 8.0
				p += Vector2(-8.0 + sway - wind_strength * 34.0, _snow_rates[i]) * delta
				p.x = fposmod(p.x, VIEW_SIZE.x)
				p.y = fposmod(p.y, VIEW_SIZE.y)
				_snow[i] = p
		if wind_strength > 0.001:
			for i in range(_wind.size()):
				var p: Vector2 = _wind[i]
				var gust := 0.8 + 0.2 * sin(_motion_time * 2.0 + float(i) * 0.7)
				p += Vector2(-_wind_rates[i] * gust, sin(_motion_time * 1.3 + float(i)) * 4.0) * delta
				p.x = fposmod(p.x, VIEW_SIZE.x)
				p.y = fposmod(p.y - 32.0, 192.0) + 32.0
				_wind[i] = p
	queue_redraw()


func apply_time(seconds: float) -> void:
	elapsed = fposmod(seconds, CYCLE_SECONDS)
	var sky_color := CLEAR_SKY
	var cloud_color := CLEAR_CLOUD
	var darkness := 0.0
	rain_strength = 0.0
	weather_name = "Ясно"
	if elapsed >= 10.0 and elapsed < 18.0:
		var t := smoothstep(10.0, 18.0, elapsed)
		sky_color = CLEAR_SKY.lerp(CLOUDY_SKY, t)
		cloud_color = CLEAR_CLOUD.lerp(CLOUDY_CLOUD, t)
		darkness = 0.30 * t
		weather_name = "Облачно"
	elif elapsed >= 18.0 and elapsed < 24.0:
		sky_color = CLOUDY_SKY
		cloud_color = CLOUDY_CLOUD
		darkness = 0.30
		weather_name = "Облачно"
	elif elapsed >= 24.0 and elapsed < 30.0:
		var t := smoothstep(24.0, 30.0, elapsed)
		sky_color = CLOUDY_SKY.lerp(RAIN_SKY, t)
		cloud_color = CLOUDY_CLOUD.lerp(RAIN_CLOUD, t)
		darkness = lerpf(0.30, 0.70, t)
		rain_strength = t
		weather_name = "Дождь"
	elif elapsed >= 30.0 and elapsed < 40.0:
		sky_color = RAIN_SKY
		cloud_color = RAIN_CLOUD
		darkness = 0.70
		rain_strength = 1.0
		weather_name = "Дождь"
	elif elapsed >= 40.0:
		var t := smoothstep(40.0, 50.0, elapsed)
		sky_color = RAIN_SKY.lerp(CLEAR_SKY, t)
		cloud_color = RAIN_CLOUD.lerp(CLEAR_CLOUD, t)
		darkness = 0.70 * (1.0 - t)
		rain_strength = 1.0 - t
		weather_name = "Дождь" if t < 0.5 else "Ясно"
	if chapter in [3, 7]:
		weather_name = "Вечер"
		sky_color = Color(1.0, 0.91, 0.88)
		cloud_color = Color(0.95, 0.86, 0.85)
		darkness = 0.10
		rain_strength = 0.0
	_apply_visuals(sky_color, cloud_color, darkness)


func _apply_visuals(sky_color: Color, cloud_color: Color, darkness: float) -> void:
	sky.modulate = sky_color
	sun.modulate.a = 1.0 - smoothstep(0.0, 0.64, darkness)
	storm.modulate = Color(0.65, 0.76, 0.88, smoothstep(0.0, 0.70, darkness) * 0.82)
	clouds.modulate = cloud_color
	high_clouds.modulate = cloud_color.lerp(Color(0.9, 0.95, 1.0), 0.12)
	# Keep player and all collectible/hazard sprites full contrast. Only
	# distant scenery and decorative pavement receive these mild tints.
	hills.modulate = Color.WHITE.lerp(Color(0.72, 0.79, 0.88), darkness)
	near.modulate = Color.WHITE.lerp(Color(0.79, 0.84, 0.91), darkness)
	ground.modulate = Color.WHITE.lerp(Color(0.85, 0.88, 0.95), darkness)
	label.text = weather_name
	queue_redraw()


func _draw() -> void:
	if snow_strength > 0.001:
		# A subtle stationary snow dusting along the foreground curb plus
		# cool aerial haze. These remain present with reduced motion.
		draw_rect(Rect2(0, 100, 480, 140), Color(0.80, 0.90, 1.0, 0.065 * snow_strength))
		for i in range(35):
			var x := fposmod(float(i) * 71.0 + 3.0, 480.0)
			var w := float(3 + (i * 13) % 8)
			var y := float(239 + i % 3)
			draw_rect(Rect2(x, y, minf(w, 480.0 - x), 1), Color(0.90, 0.97, 1.0, 0.66 * snow_strength))
	if reduced_motion:
		return
	if rain_strength > 0.001:
		# Small diagonal strokes behind actors; bounded 72 particles.
		var drop_color := Color(0.83, 0.93, 1.0, 0.40 * rain_strength)
		for p in _drops:
			draw_line(p.floor(), p.floor() + Vector2(-2 - wind_strength * 2.0, 6), drop_color, 1.0, false)
	if snow_strength > 0.001:
		for i in range(_snow.size()):
			var p := _snow[i].floor()
			var alpha := (0.55 + float(i % 4) * 0.10) * snow_strength
			var flake := Color(0.94, 0.98, 1.0, alpha)
			draw_rect(Rect2(p, Vector2.ONE), flake)
			if i % 3 == 0:
				draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), flake)
				draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), flake)
	if wind_strength > 0.001:
		var phase := 0.75 + 0.25 * sin(_motion_time * 2.0)
		for i in range(_wind.size()):
			var p := _wind[i].floor()
			if i % 3 == 0:
				var leaf := Color(0.89, 0.82, 0.53, 0.67 * wind_strength * phase)
				draw_rect(Rect2(p, Vector2(3, 1)), leaf)
				draw_rect(Rect2(p + Vector2(0, 1), Vector2(2, 1)), leaf)
			else:
				var gust := Color(0.86, 0.94, 0.97, 0.22 * wind_strength * phase)
				draw_line(p, p + Vector2(10 + i % 8, -1), gust, 1.0, false)
