extends Area2D
const ORIGINAL := [
	[preload("res://assets/hanger_a.png"), preload("res://assets/hanger_b.png"), preload("res://assets/hanger_c.png")],
	[preload("res://assets/dog_a.png"), preload("res://assets/dog_b.png")],
	[preload("res://assets/mailbox_a.png"), preload("res://assets/mailbox_b.png")],
]
const EXTRAS := ["res://assets/obstacle_crate.png", "res://assets/obstacle_puddle.png", "res://assets/obstacle_barrier.png"]
const SIZES := [Vector2(16, 28), Vector2(20, 13), Vector2(12, 24), Vector2(22, 24), Vector2(28, 8), Vector2(30, 22), Vector2(42, 72), Vector2(21,34), Vector2(29,10)]
const OFFSETS := [Vector2(0, -1), Vector2(0, 2), Vector2(0, -1), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0), Vector2(0, -23), Vector2(0,-1), Vector2.ZERO]
const ANIM_TIME := [0.35, 0.16, 0.5, 1.0, 1.0, 1.0, 1.0, 0.12, 0.08]

var kind := 0
var scored := false
var ducked := false
var hit_player := false
var warned := false
var feint := false
var _spray := 0.0
var _wheel := 0.0
var _lead := 0.0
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
		visual.scale=Vector2(0.5,0.5)
		visual.offset=Vector2(0,-2)
		visual.position=Vector2(110,-140)
		shape_node.disabled=true
		return
	if kind == 6 or kind == 8:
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

func splash() -> void:
	if not GameData.reduced_motion: _spray=0.34

func _physics_process(delta: float) -> void:
	if _spray>0.0:
		_spray=maxf(0.0,_spray-delta)
		queue_redraw()
	if kind == 7:
		_update_hawk()
	if kind == 8:
		_wheel = fmod(_wheel + 17.0*delta, TAU)
		queue_redraw()
	if _frames.size() > 1:
		_anim_t += delta
		if _anim_t >= float(ANIM_TIME[kind]):
			_anim_t = 0.0
			_f = (_f + 1) % _frames.size()
			visual.texture = _frames[_f]


func _draw() -> void:
	if _spray>0:
		var t:=1.0-_spray/0.34
		for i in 9:
			var point:=Vector2(6+(i-5)*8*t,-3-(10+i%4*4)*4*t*(1.0-t))
			draw_rect(Rect2(point,Vector2(2,3)),Color("#d2fcff") if i%2 else Color("#55c2ed"))
	if kind == 8:
		# A double kick deck, rubber wheels, turning spokes and brass trucks.
		draw_rect(Rect2(-14,4,29,2), Color("#66213047"))
		for x in [-10,10]:
			draw_rect(Rect2(x-2,-3,4,5),Color("#34324a"))
			draw_circle(Vector2(x,2),3.5,Color("#271e36"))
			draw_circle(Vector2(x,2),2.3,Color("#f7bb64"))
			draw_line(Vector2(x,2), Vector2(x,2)+Vector2.from_angle(-_wheel)*2,Color("#913c47"),1.0)
		var deck := PackedVector2Array([Vector2(-18,-7),Vector2(-13,-4), Vector2(13,-4),Vector2(18,-7)])
		draw_polyline(deck, Color("#362a48"), 6)
		draw_polyline(deck, Color("#e84868"), 3)
		draw_line(Vector2(-11,-5), Vector2(8,-5), Color("#ffe290"),1)
		for x in [-7,-2,3]: draw_line(Vector2(x,-4),Vector2(x+2,-2),Color("#fff2bd"),1)
		if not GameData.reduced_motion:
			draw_line(Vector2(21,-5), Vector2(30+sin(_wheel)*3,-5), Color("#ffefb8"),1)
			draw_line(Vector2(18,0), Vector2(24,0), Color("#f3cd80"),1)
		return
	if kind == 7:
		var near := clampf(1.0 + visual.position.y/155.0,0.0,1.0)
		var w := 8.0 + near*9.0
		var shadow := Vector2(visual.position.x,40.0)
		draw_rect(Rect2(shadow-Vector2(w,1),Vector2(2*w,2)),Color(0.12,0.09,0.22,0.30+near*0.35))
		draw_rect(Rect2(shadow-Vector2(w*0.55,2),Vector2(w*1.1,4)),Color("#60252440"))
		if _hawk_dx>80 and _hawk_dx<385 and not GameData.reduced_motion:
			var c:=Color(0.98,0.84,0.60,0.7)
			draw_line(visual.position+Vector2(15,-12),visual.position+Vector2(29,-21),c,1.0)
			draw_line(visual.position+Vector2(20,-8),visual.position+Vector2(32,-16),c,1.0)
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
	if feint:
		bird_pos.y -= 22.0 + 28.0 * (1.0-smoothstep(0.0,100.0,absf(_hawk_dx)))
	visual.position=bird_pos
	shape_node.position=bird_pos+OFFSETS[7]
	var collidable:=not feint and _hawk_dx<=115.0 and _hawk_dx>=-45.0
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

# Relative motion means a board meets the runner at the planned safe
# encounter, irrespective of acceleration, pause or floating origin.
func roll_before_step(runner_x: float) -> void:
	var target := position.x - _lead
	_lead = clampf((target-runner_x)*0.26,-85.0,112.0)
	position.x = target + _lead
