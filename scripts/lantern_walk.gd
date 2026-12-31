extends Node2D
## A third, closer scenic plane. Fixtures have a slim, desaturated silhouette
## without red warning stripes or solid spans across the player's path.
var ambient := Color.WHITE
var glow := 0.0

func update_light(tint: Color, intensity: float) -> void:
	var level := snappedf(intensity,0.02)
	if tint.to_rgba32() == ambient.to_rgba32() and level == glow:
		return
	ambient = tint
	glow = level
	queue_redraw()

func _draw() -> void:
	for x in [98, 452, 744]:
		_lamp(x, 174 if x == 452 else 180)
	for x in [185,586,851]:
		_flowers(x, Color("ffc091") if x == 586 else Color("f9b8ca"))

func _lamp(x: int, y: int) -> void:
	var iron := Color("38465d") * ambient
	var glint := Color("84949a") * ambient
	var glass := (Color("bdbabc") * ambient).lerp(Color("fff1ad"),glow)
	draw_rect(Rect2(x-2,y+6,4,234-y),iron)
	draw_rect(Rect2(x-1,y+8,1,227-y),glint)
	for offset in [10,47,55]:
		draw_rect(Rect2(x-3,y+offset,6,2),iron)
	draw_rect(Rect2(x-4,236,8,4),iron)
	draw_rect(Rect2(x-5,y-6,10,13),iron)
	draw_rect(Rect2(x-4,y-5,8,10),glass)
	draw_rect(Rect2(x+1,y-5,1,10),Color(iron,0.48))
	draw_rect(Rect2(x-6,y+5,12,2),iron)
	for j in 3:
		draw_rect(Rect2(x-8+j*2,y-7-j*2,16-4*j,2),iron)
	draw_rect(Rect2(x-1,y-14,2,3),iron)
	draw_rect(Rect2(x-5,y-9,6,1),glint)
	if glow > 0:
		for r in [25,18,12,8,5]:
			draw_circle(Vector2(x,y),r,Color(1,0.72,0.34,0.07*glow))
		for j in 12:
			draw_rect(Rect2(x-9-j,y+7+j*4,18+j*2,4),Color(1,0.74,0.48,0.09*glow*(1-j/12.0)))

func _flowers(x: int, petals: Color) -> void:
	draw_rect(Rect2(x,234,32,6),Color("655668")*ambient)
	draw_rect(Rect2(x+1,235,30,2),Color("b18478")*ambient)
	for i in 15:
		var y := 231-(i*7)%4
		draw_rect(Rect2(x+2*i,y,4,234-y),Color("45635b")*ambient)
		draw_rect(Rect2(x+2*i,y,3,2),Color("7ea764")*ambient)
		if i%2:
			draw_rect(Rect2(x+2*i,y-2,3,3),petals*ambient)
			draw_rect(Rect2(x+2*i+1,y-1,1,1),Color("fff7bd")*ambient)
	draw_rect(Rect2(x-1,233,34,2),Color("d8a78e")*ambient)
