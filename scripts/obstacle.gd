extends Area2D
const ORIGINAL := [
	[preload("res://assets/hanger_a.png"), preload("res://assets/hanger_b.png"), preload("res://assets/hanger_c.png")],
	[preload("res://assets/dog_a.png"), preload("res://assets/dog_b.png")],
	[preload("res://assets/mailbox_a.png"), preload("res://assets/mailbox_b.png")],
]
const EXTRAS := ["res://assets/obstacle_crate.png", "res://assets/obstacle_puddle.png", "res://assets/obstacle_barrier.png"]
const SIZES := [Vector2(16, 28), Vector2(20, 13), Vector2(12, 24), Vector2(22, 24), Vector2(28, 8), Vector2(30, 22), Vector2(42, 72), Vector2(42,68)]
const OFFSETS := [Vector2(0, -1), Vector2(0, 2), Vector2(0, -1), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0), Vector2(0, -23), Vector2(0,-21)]
const ANIM_TIME := [0.35, 0.16, 0.5, 1.0, 1.0, 1.0, 1.0, 0.12]

var kind := 0
var scored := false
var ducked := false
var hit_player := false
var warned := false
var target_player: CharacterBody2D
var _hawk_collidable := false
var _hawk_dx := INF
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
	if kind == 7:
		for i in 4:
			var path := "res://assets/hawk_%d.png"%i
			if ResourceLoader.exists(path): _frames.append(load(path))
		if _frames.is_empty(): _frames.append(ORIGINAL[0][0])
		visual.texture = _frames[0]
		visual.offset=Vector2(0,-15)
		visual.position=Vector2(110,-140)
		shape_node.disabled=true
		return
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
	if kind == 7:
		_update_hawk()
	if _frames.size() > 1:
		_anim_t += delta
		if _anim_t >= float(ANIM_TIME[kind]):
			_anim_t = 0.0
			_f = (_f + 1) % _frames.size()
			visual.texture = _frames[_f]


func _draw() -> void:
	if kind == 7:
		if _hawk_dx>80 and _hawk_dx<385:
			var c:=Color(0.98,0.84,0.60,0.64)
			draw_line(visual.position+Vector2(35,-25),visual.position+Vector2(63,-43),c,1.0)
			draw_line(visual.position+Vector2(40,-19),visual.position+Vector2(72,-38),c,1.0)
		return
	if kind==5:
		# Small plaque mounted above the ground barricade, outside its hitbox.
		_draw_plaque(Rect2(-22,-25,44,13))
		return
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
	_draw_plaque(Rect2(-28,-65,56,13))


func _update_hawk() -> void:
	if not is_instance_valid(target_player): return
	_hawk_dx = position.x-target_player.position.x
	# The bird visibly glides down from the sky toward the encounter. Its
	# actual collision box follows the near wing/body, never a hidden
	# ground obstacle. The low pass has a clear crouching clearance.
	var d:=smoothstep(0.0,1.0,clampf((420.0-_hawk_dx)/340.0,0.0,1.0))
	var bird_pos:=Vector2(lerpf(110.0,0.0,d),lerpf(-140.0,0.0,d))
	if _hawk_dx < -45.0:
		var leave:=clampf((-_hawk_dx-45.0)/160.0,0.0,1.0)
		bird_pos=Vector2(-85.0*leave,-100.0*leave)
	visual.position=bird_pos
	shape_node.position=bird_pos+OFFSETS[7]
	var collidable:=_hawk_dx<=115.0 and _hawk_dx>=-45.0
	if collidable!=_hawk_collidable:
		_hawk_collidable=collidable
		shape_node.set_deferred("disabled",not collidable)
	queue_redraw()


func _draw_plaque(rect: Rect2) -> void:
	draw_rect(rect,Color("#203c4b"))
	draw_rect(rect,Color("#bd9251"),false,1.0)
	draw_line(rect.position+Vector2(2,2),rect.position+Vector2(rect.size.x-2,2),Color("#f3d698"),1.0)
	draw_string(ThemeDB.fallback_font,rect.position+Vector2(0,10),"Gezzavi",HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,9,Color("#ffdf9a"))


func endless_contact_rect() -> Rect2:
	# At the contact x (within the combined half-widths), a hawk has
	# already completed its descent; it remains in its low pass until dx<-45.
	# Use that exact low-pass box independently of graphics/deferred physics.
	var size: Vector2 = SIZES[kind]
	return Rect2(position+OFFSETS[kind]-size*0.5,size)
