extends Node2D
## Cosmetic companion, positioned by the caller at the dog's ground contact.
## No physics objects, collectibles, or competing input handlers.
const Atlas := preload("res://assets/companions.png")
const Bark := preload("res://assets/pet_bark.wav")
const U := preload("res://scripts/core/ui_style.gd")
const STYLES := ["snow", "shiba", "coal"]
const CALLS := ["Гав!", "Гав-гав!", "Тяф!", "Гав! Гав!"]
const TAP_AREA := Rect2(-30, -47, 59, 48)
var kind := "snow"
var mode := "menu"
var _sprite: Sprite2D
var _sound: AudioStreamPlayer
var _bubble: Label
var _rng := RandomNumberGenerator.new()
var _phase := 0.0
var _call := -1
var _speech_left := 0.0
var _repeat_in := 0.0
var _happy := 0.0
var _next_call := 17.0
var _height := 0.0
var _shadow_span := 0

func _ready() -> void:
	_rng.randomize()
	_sprite = Sprite2D.new()
	_sprite.name = "CompanionSprite"
	_sprite.texture = Atlas
	_sprite.hframes = 8
	_sprite.vframes = 18
	_sprite.centered = false
	_sprite.offset = Vector2(-32, -49)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_sound = AudioStreamPlayer.new()
	_sound.name = "Bark"
	_sound.stream = Bark
	_sound.bus = &"Эффекты"
	add_child(_sound)
	_bubble = Label.new()
	_bubble.name = "DogCaption"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bubble.add_theme_font_size_override("font_size", 10)
	_bubble.add_theme_color_override("font_color", U.DARK)
	_bubble.add_theme_stylebox_override("normal", U.box(U.TEXT, U.DARK, 7))
	add_child(_bubble)
	configure(kind, mode)

func configure(style: String, where: String) -> void:
	kind = style if style in STYLES else "snow"
	mode = where
	if not is_node_ready() and _sprite == null:
		return
	_phase = 0.0
	_height = 0.0
	_next_call = _rng.randf_range(14.0, 22.0)
	_sprite.scale = Vector2.ONE * (0.5 if mode == "run" else 1.0)
	_sprite.position = Vector2.ZERO
	_sound.volume_db = -12.0 if mode == "run" else -6.5
	_set_pose(16 if mode == "run" else 0)
	_shadow_span = 8 if mode == "run" else 17
	set_process(mode != "run")
	hush()
	queue_redraw()

func _set_pose(frame: int) -> void:
	_sprite.frame = 48 * STYLES.find(kind) + frame

func tap(point: Vector2) -> bool:
	if mode != "menu" or not is_visible_in_tree():
		return false
	if not TAP_AREA.has_point(get_global_transform_with_canvas().affine_inverse() * point):
		return false
	# Double-taps must not produce a stack of barks.
	if _speech_left <= 0.44 and not _sound.playing:
		_bark()
	return true

func _bark() -> void:
	_call = (_call + 1) % CALLS.size()
	_next_call = _rng.randf_range(23.0, 37.0)
	_speech_left = 1.10
	_repeat_in = 0.315 if _call % 2 == 1 else 0.0
	_bubble.text = CALLS[_call]
	_bubble.size = Vector2(maxf(36.0, _bubble.get_combined_minimum_size().x), 18)
	_bubble.position = Vector2(-roundf(_bubble.size.x / 2.0), -46 if mode == "run" else -70)
	_bubble.visible = GameData.subtitles or GameData.effects_volume <= 0.0
	_voice(false)

func _voice(second: bool) -> void:
	_happy = 0.31
	if GameData.effects_volume <= 0.0:
		return
	var pitch := 1.03 if kind == "snow" else (0.94 if kind == "shiba" else 0.86)
	_sound.pitch_scale = pitch * (0.96 if second else 1.0) * _rng.randf_range(0.98, 1.03)
	_sound.play()

func hush() -> void:
	_speech_left = 0.0
	_repeat_in = 0.0
	_happy = 0.0
	if _sound != null:
		_sound.stop()
		_bubble.hide()

func _advance_bark(delta: float) -> void:
	if _speech_left <= 0.0:
		return
	_happy = maxf(_happy - delta, 0.0)
	_speech_left = maxf(_speech_left - delta, 0.0)
	if _speech_left <= 0.0:
		_bubble.hide()
	elif _repeat_in > 0.0:
		_repeat_in -= delta
		if _repeat_in <= 0.0:
			_voice(true)

func _process(delta: float) -> void:
	_advance_bark(delta)
	_phase = fmod(_phase + delta * 6.5, 16.0)
	if _happy > 0.0:
		_set_pose(44 if GameData.reduced_motion else 43 + clampi(int((0.31 - _happy) * 16.0), 0, 4))
	else:
		_set_pose(0 if GameData.reduced_motion else int(_phase))

func follow(delta: float, ground: Vector2, speed: float, jump_height: float, sliding: bool, allow_bark: bool = true) -> void:
	position = ground
	_phase = fmod(_phase + delta * clampf(speed / 5.0, 26.0, 62.0), 16.0)
	var y := maxf(0.0, jump_height * 0.76)
	var span := clampi(8 - int(y / 11.0), 3, 8)
	if span != _shadow_span:
		_shadow_span = span
		queue_redraw()
	_sprite.position.y = -roundf(y)
	if y > 0.5:
		var ascent := y >= _height
		var step := clampi(int(y / 15.0), 0, 2)
		_set_pose(32 + (step if ascent else 5 - step))
	elif sliding:
		_set_pose(38 + int(_phase * 5.0 / 16.0))
	else:
		_set_pose(16 + int(_phase))
	_height = y
	if not allow_bark:
		if _speech_left > 0.0:
			hush()
		_next_call = maxf(_next_call, 4.0)
		return
	_advance_bark(delta)
	_next_call -= delta
	if _next_call <= 0.0 and not sliding and y <= 0.5:
		_bark()
	if _bubble.visible:
		_bubble.position.y = -46 - roundf(y)

func _draw() -> void:
	# A little pixel-art contact shadow remains grounded in flight.
	var h := 1 if mode == "run" else 2
	var color := Color(0.08, 0.09, 0.21, 0.30)
	draw_rect(Rect2(-_shadow_span, -h, 2 * _shadow_span, h), color)
	draw_rect(Rect2(-_shadow_span + 2, 0, 2 * _shadow_span - 4, h), color)
