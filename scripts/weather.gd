extends Node2D
## Visual-only weather cycle. Never touches physics, score, timer or global RNG.
## Clear → cloudy → rain → clear; fades over several seconds.
const CYCLE_SECONDS := 50.0
const CLEAR_SKY := Color(1, 1, 1)
const CLOUDY_SKY := Color(0.78, 0.84, 0.91)
const RAIN_SKY := Color(0.63, 0.71, 0.82)
const CLEAR_CLOUD := Color(1, 1, 1, 1)
const CLOUDY_CLOUD := Color(0.71, 0.77, 0.86, 1)
const RAIN_CLOUD := Color(0.52, 0.60, 0.71, 1)
const DROP_COUNT := 72
const VIEW_SIZE := Vector2(480, 270)

var elapsed := 0.0
var rain_strength := 0.0
var weather_name := "Ясно"
var chapter := -1
var reduced_motion := false
var _drops := PackedVector2Array()
var _rates := PackedFloat32Array()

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
	apply_time(0.0)


func configure(route: int, reduce_motion: bool) -> void:
	chapter = route
	reduced_motion = reduce_motion
	# Distinct weather moods, without impacting collision or speed.
	var starts: Array[float] = [0.0, 15.0, 30.0, 0.0]
	apply_time(starts[route] if route >= 0 and route <= 3 else 0.0)
	for cloud in [storm, clouds, high_clouds]:
		cloud.set_process(not reduced_motion)


func _process(delta: float) -> void:
	apply_time(elapsed + delta)
	if rain_strength > 0.001 and not reduced_motion:
		for i in range(_drops.size()):
			var p: Vector2 = _drops[i]
			p += Vector2(-30.0, _rates[i]) * delta
			p.x = fposmod(p.x, VIEW_SIZE.x)
			p.y = fposmod(p.y, VIEW_SIZE.y)
			_drops[i] = p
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
	if chapter == 3:
		weather_name = "Вечер"
		sky_color = Color(1.0, 0.91, 0.88)
		cloud_color = Color(0.95, 0.86, 0.85)
		darkness = 0.10
		rain_strength = 0.0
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
	if rain_strength <= 0.001 or reduced_motion:
		return
	# Screen-space rain lives behind the actors and obstacles. The alpha is
	# deliberately bounded and there are only 72 short pixel lines.
	var drop_color := Color(0.83, 0.93, 1.0, 0.40 * rain_strength)
	for i in range(_drops.size()):
		var p: Vector2 = _drops[i].floor()
		draw_line(p, p + Vector2(-2, 6), drop_color, 1.0, false)
