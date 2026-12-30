extends Area2D
const ORIGINAL := [
	[preload("res://assets/hanger_a.png"), preload("res://assets/hanger_b.png"), preload("res://assets/hanger_c.png")],
	[preload("res://assets/dog_a.png"), preload("res://assets/dog_b.png")],
	[preload("res://assets/mailbox_a.png"), preload("res://assets/mailbox_b.png")],
]
const EXTRAS := ["res://assets/obstacle_crate.png", "res://assets/obstacle_puddle.png", "res://assets/obstacle_barrier.png"]
const SIZES := [Vector2(16, 28), Vector2(20, 13), Vector2(12, 24), Vector2(22, 24), Vector2(28, 8), Vector2(30, 22), Vector2(42, 72)]
const OFFSETS := [Vector2(0, -1), Vector2(0, 2), Vector2(0, -1), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0), Vector2(0, -23)]
const ANIM_TIME := [0.35, 0.16, 0.5, 1.0, 1.0, 1.0, 1.0]

var kind := 0
var scored := false
var ducked := false
var hit_player := false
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
	if kind == 6:
		visual.hide()
		queue_redraw()
		return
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


func _draw() -> void:
	if kind != 6: return
	# A visible overhead barrier: support columns are outside the collision
	# box; the hanging panel can be passed by crouching under it.
	draw_rect(Rect2(-29,-51,4,91), Color("#516777"))
	draw_rect(Rect2(25,-51,4,91), Color("#516777"))
	draw_rect(Rect2(-31,-51,62,6), Color("#48758b"))
	draw_rect(Rect2(-22,-59,44,72), Color("#806446"))
	draw_rect(Rect2(-22,-13,44,26), Color("#dca34c"))
	draw_rect(Rect2(-22,-13,44,26), Color("#4b3540"),false,2)
	for i in range(-18,20,12):
		draw_line(Vector2(i,-10),Vector2(i+8,10),Color("#403644"),4)
	draw_rect(Rect2(-9,-48,18,24),Color("#1e4158"))
	draw_line(Vector2(0,-45),Vector2(0,-33),Color.WHITE,2)
	draw_line(Vector2(-5,-38),Vector2(0,-33),Color.WHITE,2)
	draw_line(Vector2(5,-38),Vector2(0,-33),Color.WHITE,2)
