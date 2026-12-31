extends Node2D
## Menu-only articulated portrait: rig the original pixel atlas without
## modifying its source or the runner's animation states. All coordinates
## are in the existing 256px sprite cell, with a stationary foot anchor.
const ART := "res://assets/sakura/menu_gesture/"
const PIVOT := Vector2(128,240)
const SHOULDER := Vector2(119,108)
const REST_HAND := Vector2(114,160)
const TARGETS := {
	"hat": Vector2(132,64), "hair":Vector2(99,86),
	"face":Vector2(143,92), "uniform":Vector2(137,121),
	"bag":Vector2(100,153), "hands":Vector2(87,101),
	"shoes":Vector2(138,173)
}
var active_zone := ""
var elapsed := 0.0
var duration := 1.65
var variant := 0
var hand := REST_HAND
var joint := Vector2(114,135)
var blend := 0.0
var pose_signature := Vector3.ZERO
var _body: Texture2D
var _upper: Texture2D
var _lower: Texture2D
var _whole: Texture2D
var _host: Sprite2D

func setup(host:Sprite2D) -> void:
	_host=host
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	visible=false
	# Four tiny lossless textures are cut once offline from the neutral
	# frame. Never read back the 2048x3072 gameplay atlas on Android.
	_body=load(ART+"body.png") if ResourceLoader.exists(ART+"body.png") else null
	_upper=load(ART+"upper.png") if ResourceLoader.exists(ART+"upper.png") else null
	_lower=load(ART+"lower.png") if ResourceLoader.exists(ART+"lower.png") else null
	_whole=load(ART+"whole.png") if ResourceLoader.exists(ART+"whole.png") else null


func begin(zone:String, seed_variant:String) -> void:
	if not TARGETS.has(zone): return
	if _body==null or _upper==null or _lower==null or _whole==null:
		_host.show_emotion("happy",1.1)
		return
	active_zone=zone
	elapsed=0
	variant=absi(seed_variant.hash())%3
	material=_host.material
	_host.self_modulate=Color(1,1,1,0)
	visible=true
	step(0.0)

func stop() -> void:
	active_zone=""
	visible=false
	if is_instance_valid(_host): _host.self_modulate=Color.WHITE

func step(delta:float) -> void:
	if not visible: return
	elapsed+=maxf(0,delta)
	if elapsed>=duration:
		stop()
		return
	var t:=elapsed/duration
	blend=smoothstep(0.0,0.22,t)*(1.0-smoothstep(0.66,1.0,t))
	var target:Vector2=TARGETS[active_zone]
	var oscillation:=sin(t*TAU*(2.0 if variant!=2 else 3.0))
	if active_zone=="hands": target.x+=7*oscillation*blend
	if active_zone=="hat": target.x+=3*oscillation*blend
	if active_zone=="hair": target.y+=5*oscillation*blend
	if active_zone=="bag": target.y-=3*blend
	if active_zone=="shoes": target.x+=5*blend
	if active_zone=="face": target.y+=2*oscillation*blend
	if active_zone=="uniform": target.x+=3*oscillation*blend
	hand=REST_HAND.lerp(target,blend)
	var d:=target-SHOULDER
	var reach:=clampf(d.length(),3,57)
	var unit:=d.normalized()
	var mid:float=(28.0*28.0-32.0*32.0+reach*reach)/(2*reach)
	var bend:=sqrt(maxf(0,28.0*28.0-mid*mid))
	var target_joint:=SHOULDER+unit*mid+Vector2(unit.y,-unit.x)*(-bend if unit.y >= 0.0 else bend)
	joint=Vector2(114,135).lerp(target_joint,blend)
	pose_signature=Vector3(hand.x,hand.y,blend)
	queue_redraw()

func _draw() -> void:
	if not visible or _body==null: return
	var angle:=0.0
	var shift:=Vector2.ZERO
	match active_zone:
		"hat": angle=-0.025*blend
		"hair": angle=-0.055*blend
		"face": angle=0.060*blend
		"uniform": shift.y=-3*blend
		"bag": angle=-0.045*blend
		"hands": shift.y=-2*blend
		"shoes": angle=0.075*blend;shift.y=4*blend
	draw_set_transform(shift,angle)
	if blend<0.04:
		draw_texture(_whole,-PIVOT)
		return
	draw_texture(_body,-PIVOT)
	# Existing sleeve textiles use identical shader/material as the selected
	# skin. Upper/lower links pivot together and return smoothly to rest.
	var shoulder:= (SHOULDER-PIVOT).rotated(angle)+shift
	var elbow:= (joint-PIVOT).rotated(angle)+shift
	var wrist:= (hand-PIVOT).rotated(angle)+shift
	draw_set_transform(shoulder,(elbow-shoulder).angle()-PI/2)
	draw_texture_rect(_upper,Rect2(-8,-5,16,shoulder.distance_to(elbow)+6),false)
	draw_set_transform(elbow,(wrist-elbow).angle()-PI/2)
	draw_texture_rect(_lower,Rect2(-7,-4,15,elbow.distance_to(wrist)+10),false)
	draw_set_transform(shift,angle)
	if active_zone=="face" or active_zone=="hair":
		var blush:=Color(0.93,0.36,0.40,0.48*blend)
		draw_rect(Rect2(Vector2(130,87)-PIVOT,Vector2(7,3)),blush)
		draw_rect(Rect2(Vector2(149,86)-PIVOT,Vector2(3,2)),blush)
		if elapsed>0.40 and elapsed<0.55:
			draw_line(Vector2(135,81)-PIVOT,Vector2(142,81)-PIVOT,Color("#5e3040"),2.0)
