extends Area2D
signal collected(kind: String)
var kind := "mail"
var _t := 0.0
var _taken := false
var manual_collection := false
@onready var visual: Sprite2D = $Visual

func _ready() -> void:
	add_to_group("pickups")
	_t = randf() * TAU
	if kind == "stamp" and ResourceLoader.exists("res://assets/stamp.png"):
		visual.texture = load("res://assets/stamp.png")
	elif kind == "stamp":
		visual.modulate = Color("#e9a8bf")
	if not manual_collection:
		body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if GameData.reduced_motion:
		return
	_t += delta * 3.0
	visual.position.y = sin(_t) * 2.0

func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		collect()


func collect() -> void:
	if _taken: return
	_taken = true
	collected.emit(kind)
	queue_free()


func endless_contact_rect() -> Rect2:
	var shape_node: CollisionShape2D = $CollisionShape2D
	var size: Vector2 = shape_node.shape.size
	return Rect2(position+shape_node.position-size*0.5,size)
