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
	# Анимация следует фактическому состоянию после физики, а не меняет его.
	if not is_on_floor():
		visual.show_jump(velocity.y, JUMP_VELOCITY, speed)
	else:
		visual.advance_ground(delta, speed)

func _unhandled_input(event: InputEvent) -> void:
	if dead:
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
	if dead or not is_on_floor():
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


func die() -> void:
	if dead:
		return
	dead = true
	died.emit()
