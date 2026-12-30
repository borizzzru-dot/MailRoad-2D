extends Area2D
const ORIGINAL := [
	[preload("res://assets/hanger_a.png"), preload("res://assets/hanger_b.png"), preload("res://assets/hanger_c.png")],
	[preload("res://assets/dog_a.png"), preload("res://assets/dog_b.png")],
	[preload("res://assets/mailbox_a.png"), preload("res://assets/mailbox_b.png")],
]
const EXTRAS := ["res://assets/obstacle_crate.png", "res://assets/obstacle_puddle.png", "res://assets/obstacle_barrier.png"]
const SIZES := [Vector2(16, 28), Vector2(20, 13), Vector2(12, 24), Vector2(22, 24), Vector2(28, 8), Vector2(30, 22)]
const OFFSETS := [Vector2(0, -1), Vector2(0, 2), Vector2(0, -1), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0)]
const ANIM_TIME := [0.35, 0.16, 0.5, 1.0, 1.0, 1.0]

var kind := 0
var scored := false
var _anim_t := 0.0
var _f := 0
var _frames: Array[Texture2D] = []
@onready var visual: Sprite2D = $Visual
@onready var shape_node: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	add_to_group("obstacles")
	kind = clampi(kind, 0, SIZES.size()-1)
	var rect := RectangleShape2D.new()
	rect.size = SIZES[kind]
	shape_node.shape = rect
	shape_node.position = OFFSETS[kind]
	if kind <= 2:
		_frames.assign(ORIGINAL[kind])
	else:
		var path: String = EXTRAS[kind - 3]
		if ResourceLoader.exists(path):
			_frames.append(load(path))
		else:
			# Independent source test fallback until final district art is imported.
			_frames.append(ORIGINAL[2][0])
			visual.scale = SIZES[kind] / _frames[0].get_size()
	visual.texture = _frames[0]

func _physics_process(delta: float) -> void:
	if _frames.size() > 1:
		_anim_t += delta
		if _anim_t >= float(ANIM_TIME[kind]):
			_anim_t = 0.0
			_f = (_f + 1) % _frames.size()
			visual.texture = _frames[_f]
