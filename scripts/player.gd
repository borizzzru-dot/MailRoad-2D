extends CharacterBody2D

const JUMP_VELOCITY := -380.0
const GRAVITY := 1100.0
# Переменная сила прыжка: пока кнопка держится — прыжок на полную высоту (как раньше),
# отпустил раньше — прыжок обрезается до короткого тапа
const JUMP_CUT := 0.5  # доля скорости, которая остаётся при раннем отпускании

signal died
signal physics_advanced(from: Vector2, to: Vector2, crouched: bool)

var speed := 180.0
var dead := false
var _jump_held := false
var _cut_done := false
var _jump_buffer_remaining := 0.0
var _jump_sources: Dictionary = {}
const JUMP_BUFFER_SECONDS := 0.14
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
		# Crouch takes priority over a pending tap, never launches on release.
		_jump_buffer_remaining=0.0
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
	if _jump_buffer_remaining>0.0:
		_jump_buffer_remaining=maxf(0.0,_jump_buffer_remaining-delta)
		if is_on_floor() and not crouching and _crouch_sources.is_empty() and velocity.y>=0.0:
			_launch_jump(not _jump_sources.is_empty())
			_jump_buffer_remaining=0.0
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	# Почтальонка сама бежит вперёд по миру. Физика прежняя.
	var previous_position := position
	var was_crouching := crouching
	position.x += speed * delta
	move_and_slide()
	queue_redraw()
	_update_crouch()
	physics_advanced.emit(previous_position,position,was_crouching)
	if dead: return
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
	# Touch and real mouse are routed exactly once by the game's _input.
	if dead or not event is InputEventKey: return
	if event.keycode in [KEY_DOWN,KEY_S,KEY_CTRL]:
		set_crouch(event.pressed,"key_%d"%event.keycode)
		get_viewport().set_input_as_handled()
	elif event.keycode in [KEY_SPACE,KEY_UP,KEY_W]:
		if event.pressed and not event.echo:
			press_jump("key_%d"%event.keycode)
		elif not event.pressed:
			release_jump("key_%d"%event.keycode)
		get_viewport().set_input_as_handled()

func press_jump(source: String) -> void:
	if dead or not _crouch_sources.is_empty(): return
	var was_empty:=_jump_sources.is_empty()
	_jump_sources[source]=true
	# A second held pointer does not start another jump.
	if not was_empty: return
	_jump_buffer_remaining=JUMP_BUFFER_SECONDS
	if is_on_floor() and not crouching and velocity.y>=0.0:
		_launch_jump(true)
		_jump_buffer_remaining=0.0

func release_jump(source: String) -> void:
	if not _jump_sources.has(source): return
	_jump_sources.erase(source)
	if _jump_sources.is_empty(): _release_jump()

func request_jump() -> void:
	# Direct game/test requests preserve original full-jump semantics.
	if dead or not is_on_floor() or crouching or not _crouch_sources.is_empty() or velocity.y<0.0: return
	_launch_jump(true)

func _launch_jump(held: bool) -> void:
	velocity.y=JUMP_VELOCITY if held else JUMP_VELOCITY*JUMP_CUT
	jump_sfx.play()
	_jump_held=held
	_cut_done=not held
	_jump_serial+=1

func _release_jump() -> void:
	_jump_held=false
	if not _cut_done and velocity.y<0.0:
		velocity.y*=JUMP_CUT
		_cut_done=true

func reset_input() -> void:
	_jump_sources.clear()
	_jump_buffer_remaining=0.0
	_release_jump()
	_crouch_sources.clear()
	_update_crouch()


func die() -> void:
	if dead:
		return
	dead = true
	died.emit()

# Lightweight contact shadow; it remains on the road during flight.
func _draw() -> void:
	var floor_y:=240.0
	var level:=get_parent()
	if level and level.has_method("_rise"): floor_y+=level._rise(position.x)
	var off:=floor_y-position.y
	var width:=clampf(11.5-maxf(0.0,off-18.0)*0.091,5.0,11.5)
	draw_rect(Rect2(2-width,off-1,width*2,2),Color(0.15,0.105,0.24,0.23))
	draw_rect(Rect2(2-width*0.68,off-1,width*1.36,1),Color(0.10,0.08,0.18,0.22))
