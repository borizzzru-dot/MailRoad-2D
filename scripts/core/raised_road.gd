extends Node2D
## The road rises and falls once per 1920px. This divides the endless
## origin stride exactly; an origin shift never changes the runner's height.
const PERIOD := 1920.0
var ground: Sprite2D
var runner: Node2D
var phase := 0.0

static func rise(x: float) -> float:
	var d := fposmod(x, PERIOD) - 985.0
	if absf(d) >= 300.0: return 0.0
	return -29.0 * (1.0 + cos(d * PI / 300.0)) * 0.5

func _process(_delta: float) -> void:
	if is_instance_valid(runner): queue_redraw()

func _draw() -> void:
	if not is_instance_valid(runner) or ground.texture == null: return
	var left := floorf((runner.position.x-104.0)/4.0)*4.0
	# Sample the current district's pavement. Keep its own stripe pattern
	# and extend the coloured bank to cover the space under the slope.
	for i in 136:
		var x := left+i*4.0
		var offset := roundf(rise(x+phase+2.0))
		if offset >= 0.0: continue
		var y := 240.0+offset
		var u := fposmod(x-4.0*roundf((runner.position.x-80.0)*0.5625/4.0),480.0)
		draw_rect(Rect2(x,y+10,4,260-y),Color("#594558"))
		draw_texture_rect_region(ground.texture,Rect2(x,y,4,26),Rect2(u,0,4,26),ground.modulate * ground.self_modulate)
		draw_rect(Rect2(x,y,4,1), Color("#ffe2aa"))
		if offset < -14 and int(x)%24 == 0:
			draw_rect(Rect2(x,y+24,3,3),Color("#f1bf89"))
