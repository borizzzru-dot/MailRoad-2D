extends CharacterBody2D

const JUMP_VELOCITY := -380.0
const GRAVITY := 1100.0
# Переменная сила прыжка: пока кнопка держится — прыжок на полную высоту (как раньше),
# отпустил раньше — прыжок обрезается до короткого тапа
const JUMP_CUT := 0.5  # доля скорости, которая остаётся при раннем отпускании

signal died

var speed := 180.0
var dead := false
var _jump_held := false
var _cut_done := false
var _jump_touch := -1
var _jump_serial := 0
var crouching := false
var _crouch_sources: Dictionary = {}
var _stand_shape := RectangleShape2D.new()
var _crouch_shape := RectangleShape2D.new()
@onready var hitbox: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	_stand_shape.size = Vector2(20,36)
	_crouch_shape.size = Vector2(20,18)
	hitbox.shape = _stand_shape
	hitbox.position = Vector2(2,0)

func set_crouch(pressed: bool, source: String = "button") -> void:
	if pressed:
		_crouch_sources[source] = true
	else:
		_crouch_sources.erase(source)
	_update_crouch()

func _update_crouch() -> void:
	var next := not _crouch_sources.is_empty() and is_on_floor() and not dead and velocity.y >= 0.0
	if next == crouching: return
	crouching = next
	hitbox.set_deferred("shape", _crouch_shape if crouching else _stand_shape)
	hitbox.set_deferred("position", Vector2(2,9 if crouching else 0))

@onready var visual = $Visual
@onready var jump_sfx: AudioStreamPlayer = $JumpSfx


func _physics_process(delta: float) -> void:
	if dead:
		return
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	# Почтальонка сама бежит вперёд по миру. Физика прежняя.
	position.x += speed * delta
	move_and_slide()
	_update_crouch()
	# Анимация следует фактическому состоянию после физики, а не меняет его.
	if not is_on_floor():
		visual.show_jump(velocity.y, JUMP_VELOCITY, speed)
	elif crouching:
		if visual.has_method("show_crouch"):
			visual.show_crouch(delta, speed)
		else:
			visual.advance_ground(delta,speed)
			visual.scale.y = visual.sprite_scale * 0.50
	else:
		visual.advance_ground(delta, speed)
		if not visual.has_method("show_crouch"):
			visual.scale.y = visual.sprite_scale

func _unhandled_input(event: InputEvent) -> void:
	if dead:
		return
	if event is InputEventKey and event.keycode in [KEY_DOWN, KEY_S, KEY_CTRL]:
		set_crouch(event.pressed, "key_%d" % event.keycode)
		get_viewport().set_input_as_handled()
		return
	var want_jump := false
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and _jump_touch == -1 and not get_parent().blocks_jump_at(event.position):
			_jump_touch = event.index
			want_jump = true
		elif event.index == _jump_touch and not event.pressed:
			_jump_touch = -1
			_release_jump()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Touch-generated mouse events have already been handled by ScreenTouch.
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event.pressed:
			want_jump = not get_parent().blocks_jump_at(event.position)
		else:
			_release_jump()
	elif event is InputEventKey and event.keycode in [KEY_SPACE, KEY_UP, KEY_W]:
		if event.pressed and not event.echo:
			want_jump = true
		elif not event.pressed:
			_release_jump()
	if want_jump:
		request_jump()


func request_jump() -> void:
	if dead or not is_on_floor() or crouching or not _crouch_sources.is_empty():
		return
	velocity.y = JUMP_VELOCITY
	jump_sfx.play()
	_jump_held = true
	_cut_done = false
	_jump_serial += 1


func _release_jump() -> void:
	_jump_held = false
	if not _cut_done and velocity.y < 0.0:
		velocity.y *= JUMP_CUT
		_cut_done = true


func reset_input() -> void:
	_jump_touch = -1
	_jump_held = false
	_crouch_sources.clear()
	_update_crouch()


func die() -> void:
	if dead:
		return
	dead = true
	died.emit()
