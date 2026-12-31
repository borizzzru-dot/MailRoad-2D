extends Sprite2D
## Render-only animator. Every sprite has the same feet pivot and does not
## change the gameplay collider. A single mobile-friendly atlas is mirrored
## around its central X pivot rather than loading a second mirrored texture.
const RIGHT_ATLAS: Texture2D = preload("res://assets/sakura/sakura_v15.png")
const RUN_ATLAS: Texture2D = preload("res://assets/sakura/sakura_run_v18.png")
const Wardrobe := preload("res://scripts/core/wardrobe.gd")
const DYE := preload("res://scripts/core/uniform.gdshader")
var current_skin := "post"
const CELL := 256
const COLUMNS := 8
const PIVOT := Vector2(128, 240)
const IDLE_COUNT := 16
const RUN_COUNT := 48
const JUMP_COUNT := 15
const CROUCH_COUNT := 16
const TOTAL_COUNT := 91
const STARTS := {"idle": 0, "run": 16, "jump": 48, "crouch": 63, "hurt": 79, "happy": 82, "worried": 85, "celebrate": 88}
const COUNTS := {"idle": IDLE_COUNT, "run": RUN_COUNT, "jump": JUMP_COUNT, "crouch": CROUCH_COUNT, "hurt": 3, "happy": 3, "worried": 3, "celebrate": 3}
const JUMP_DURATIONS := [0.045, 0.045, 0.045, 0.045, 0.0325, 0.0325, 0.035, 0.035, 0.055, 0.055, 0.035, 0.035, 0.05, 0.05, 0.120]
const JUMP_DURATION := 0.715
const EMOTION_DURATIONS := {
	"hurt": [0.090, 0.065, 0.130],
	"happy": [0.090, 0.070, 0.150],
	"worried": [0.100, 0.080, 0.160],
	"celebrate": [0.110, 0.080, 0.180],
}

@export var idle_preview := false
@export var sprite_scale := 0.2
var animation := "idle"
var frame_index := 0
var facing_right := true
var _elapsed := 0.0
var _frames: Array[Texture2D] = []
var _run_frames: Array[Texture2D] = []
var _emotion := ""
var _emotion_elapsed := 0.0
var _emotion_duration := 0.0


func _ready() -> void:
	centered = false
	offset = -PIVOT
	scale = Vector2.ONE * sprite_scale
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_frames()
	var progress := get_node_or_null("/root/GameData")
	if progress != null:
		apply_skin(progress.skin_id)
	_show("idle", 0)
	set_process(idle_preview)


func apply_skin(id: String) -> void:
	if id not in Wardrobe.SKINS or current_skin == id:
		return
	current_skin = id
	if id == "post":
		material = null
		return
	var swatch: Dictionary = Wardrobe.ITEMS[id]
	var dye := ShaderMaterial.new()
	dye.shader = DYE
	dye.set_shader_parameter("shade", Color(swatch.shade))
	dye.set_shader_parameter("mid", Color(swatch.mid))
	dye.set_shader_parameter("highlight", Color(swatch.light))
	material = dye


func _build_frames() -> void:
	for i in range(TOTAL_COUNT):
		var cell := AtlasTexture.new()
		cell.atlas = RIGHT_ATLAS
		cell.region = Rect2(Vector2((i % COLUMNS) * CELL, floori(float(i) / COLUMNS) * CELL), Vector2(CELL, CELL))
		cell.filter_clip = true
		_frames.append(cell)

	for i in range(RUN_COUNT):
		var cell := AtlasTexture.new()
		cell.atlas = RUN_ATLAS
		cell.region = Rect2(Vector2((i % COLUMNS) * CELL, floori(float(i) / COLUMNS) * CELL), Vector2(CELL, CELL))
		cell.filter_clip = true
		_run_frames.append(cell)


func _process(delta: float) -> void:
	if idle_preview:
		advance_ground(delta, 0.0)


func _set_facing(speed: float) -> void:
	if absf(speed) > 0.01:
		facing_right = speed > 0.0
		flip_h = not facing_right


func _show(next: String, index: int) -> void:
	animation = next
	frame_index = clampi(index, 0, int(COUNTS[next]) - 1)
	texture = _run_frames[frame_index] if animation == "run" else _frames[int(STARTS[animation]) + frame_index]


func _advance_loop(delta: float, next: String, duration: float) -> void:
	if animation != next:
		_elapsed = 0.0
		_show(next, 0)
		return
	_elapsed += maxf(delta, 0.0)
	var advances := floori(_elapsed / duration)
	if advances > 0:
		_elapsed = fmod(_elapsed, duration)
		_show(next, (frame_index + advances) % int(COUNTS[next]))


func _cancel_emotion() -> void:
	_emotion = ""
	_emotion_elapsed = 0.0


func show_emotion(name: String, duration: float = -1.0) -> void:
	# Action poses always win: never render a standing pose under a barrier
	# or during flight just because a delivery score changed.
	if not EMOTION_DURATIONS.has(name) or animation in ["jump", "crouch"]:
		return
	_emotion = name
	_emotion_elapsed = 0.0
	var timings: Array = EMOTION_DURATIONS[name]
	var total := 0.0
	for seconds in timings:
		total += float(seconds)
	_emotion_duration = total if duration <= 0.0 else clampf(duration, 0.12, 1.25)
	_show(name, 0)


func _advance_emotion(delta: float) -> bool:
	if _emotion.is_empty():
		return false
	_emotion_elapsed += maxf(delta, 0.0)
	if _emotion_elapsed >= _emotion_duration:
		_cancel_emotion()
		return false
	var timings: Array = EMOTION_DURATIONS[_emotion]
	var total := 0.0
	for seconds in timings:
		total += float(seconds)
	var remaining := (_emotion_elapsed / _emotion_duration) * total
	for i in range(timings.size()):
		remaining -= float(timings[i])
		if remaining < 0.0:
			_show(_emotion, i)
			return true
	_show(_emotion, timings.size() - 1)
	return true


func advance_ground(delta: float, speed: float) -> void:
	_set_facing(speed)
	if _advance_emotion(delta):
		return
	var running := absf(speed) > 0.01
	var duration := (0.64 / RUN_COUNT) / clampf(sqrt(absf(speed) / 180.0), 0.75, 1.30) if running else 0.090
	_advance_loop(delta, "run" if running else "idle", duration)


func show_crouch(delta: float, speed: float) -> void:
	_set_facing(speed)
	_cancel_emotion()
	# Eight newly generated pose keys + eight motion-compensated in-betweens.
	# Frame 0 is already fully lowered, matching the short collider on
	# the exact simulation tick that the player presses down.
	var duration := 0.046 / clampf(absf(speed) / 140.0, 0.65, 1.6)
	_advance_loop(delta, "crouch", duration)


func show_jump(vertical_velocity: float, launch_velocity: float, horizontal_speed: float) -> void:
	_set_facing(horizontal_speed)
	_cancel_emotion()
	_elapsed = 0.0
	# Real velocity, not a free-running clock, drives all 15 flight poses.
	# Short released jumps skip appropriate poses; landing is never delayed.
	var phase := clampf((vertical_velocity - launch_velocity) / maxf(1.0, -2.0 * launch_velocity), 0.0, 1.0)
	var remaining := phase * JUMP_DURATION
	var index := JUMP_COUNT - 1
	for i in range(JUMP_COUNT):
		remaining -= JUMP_DURATIONS[i]
		if remaining < 0.0:
			index = i
			break
	_show("jump", index)
