extends Sprite2D
## Render-only animator for the supplied 256 px Sakura atlas.
## Origin is the feet pivot; the existing player collision never scales.
const RIGHT_ATLAS: Texture2D = preload("res://assets/sakura/sakura_right.png")
const LEFT_ATLAS: Texture2D = preload("res://assets/sakura/sakura_left.png")
const CELL := 256
const COLUMNS := 8
const PIVOT := Vector2(128, 240)
const IDLE_COUNT := 8
const RUN_COUNT := 16
const JUMP_COUNT := 8
const JUMP_DURATIONS := [0.090, 0.090, 0.065, 0.070, 0.110, 0.070, 0.100, 0.120]
const JUMP_DURATION := 0.715

@export var idle_preview := false
@export var sprite_scale := 0.2
var animation := "idle"
var frame_index := 0
var facing_right := true
var _elapsed := 0.0
var _right_frames: Array[Texture2D] = []
var _left_frames: Array[Texture2D] = []


func _ready() -> void:
	centered = false
	offset = -PIVOT
	scale = Vector2.ONE * sprite_scale
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_frames(RIGHT_ATLAS, _right_frames)
	_build_frames(LEFT_ATLAS, _left_frames)
	_show("idle", 0)
	set_process(idle_preview)


func _build_frames(atlas: Texture2D, frames: Array[Texture2D]) -> void:
	for i in range(IDLE_COUNT + RUN_COUNT + JUMP_COUNT):
		var cell := AtlasTexture.new()
		cell.atlas = atlas
		cell.region = Rect2(Vector2((i % COLUMNS) * CELL, floori(float(i) / COLUMNS) * CELL), Vector2(CELL, CELL))
		cell.filter_clip = true
		frames.append(cell)


func _process(delta: float) -> void:
	if idle_preview:
		advance_ground(delta, 0.0)


func _set_facing(speed: float) -> void:
	if absf(speed) > 0.01:
		facing_right = speed > 0.0


func _show(next: String, index: int) -> void:
	animation = next
	frame_index = index
	var first := 0
	if animation == "run":
		first = IDLE_COUNT
	elif animation == "jump":
		first = IDLE_COUNT + RUN_COUNT
	var frames: Array[Texture2D] = _right_frames if facing_right else _left_frames
	texture = frames[first + frame_index]


func advance_ground(delta: float, speed: float) -> void:
	_set_facing(speed)
	var running := absf(speed) > 0.01
	var next := "run" if running else "idle"
	var count := RUN_COUNT if running else IDLE_COUNT
	var duration := 0.065 / clampf(absf(speed) / 180.0, 0.5, 2.0) if running else 0.180
	if animation != next:
		_elapsed = 0.0
		_show(next, 0)
	else:
		_elapsed += maxf(delta, 0.0)
		var advances := floori(_elapsed / duration)
		if advances > 0:
			_elapsed = fmod(_elapsed, duration)
		_show(next, (frame_index + advances) % count)


func show_jump(vertical_velocity: float, launch_velocity: float, horizontal_speed: float) -> void:
	_set_facing(horizontal_speed)
	_elapsed = 0.0
	# Use actual vertical velocity instead of guessing flight duration. A
	# short released jump skips airborne poses naturally; landing is never
	# delayed to wait for the animation. The 8-frame sequence never loops.
	var phase := clampf((vertical_velocity - launch_velocity) / maxf(1.0, -2.0 * launch_velocity), 0.0, 1.0)
	var remaining := phase * JUMP_DURATION
	var index := JUMP_COUNT - 1
	for i in range(JUMP_COUNT):
		remaining -= JUMP_DURATIONS[i]
		if remaining < 0:
			index = i
			break
	_show("jump", index)
