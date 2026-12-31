extends Node2D
## The play clock, not wall time, drives all light. Pauses, checkpoints and
## replay use the same palette. Weather retains independent control of modulate.
const Route := preload("res://scripts/core/route_layout.gd")
const Street := preload("res://scripts/lantern_walk.gd")
const PERIOD := 144.0
const KEYS := [0.0, 32.0, 56.0, 79.0, 101.0, 122.0, PERIOD]
# Zenith, horizon, clouds, mountains, buildings, roadway. Each sky stop
# preserves a little of the underlying hand-painted district gradient.
const DAWN := [Color("9769cc"),Color("ffbc75"),Color("ffddd0"),Color("f9bfac"),Color("ffe1cf"),Color("ffead7")]
const NOON := [Color("2686dc"),Color("b6f5ff"),Color.WHITE,Color.WHITE,Color.WHITE,Color.WHITE]
const DUSK := [Color("603c9c"),Color("ff944b"),Color("ffb391"),Color("de8691"),Color("ffb19e"),Color("ffc09a")]
const NIGHT := [Color("0c133b"),Color("425da0"),Color("535486"),Color("59629e"),Color("838ac8"),Color("9b9ec5")]
const PALETTES := [DAWN, NOON, NOON, DUSK, NIGHT, NIGHT, DAWN]
const NIGHT_LEVEL := [0.0,0.0,0.0,0.0,1.0,1.0,0.0]
const SKY_DEPTH := [0.73,0.36,0.36,0.85,0.99,0.99,0.73]
const LAMPS := [0.42,0.0,0.0,0.65,1.0,1.0,0.42]

var game: Node
var street: Node2D
var still := false
var time := 0.0
var night := 0.0
var top := Color.WHITE
var horizon := Color.WHITE
var opacity := 0.0
var visibility := 1.0
var last_tick := -1
var period_name := ""
@onready var bg := get_parent().get_parent()
@onready var sun: Sprite2D = bg.get_node("SkyLayer/Sun")
@onready var sky: Sprite2D = bg.get_node("SkyLayer/Sky")

static func install(main: Node, reduced: bool) -> void:
	var background := main.get_node_or_null("ParallaxBackground")
	if background == null or not "_campaign_elapsed" in main:
		return
	var node = background.get_node_or_null("SkyLayer/Daylight")
	if node == null:
		var band := ParallaxLayer.new()
		band.name = "LanternLayer"
		band.motion_mirroring = Vector2(960,0)
		band.motion_scale = Vector2(0.375,1) # integral 75 repeats per endless rebase
		background.add_child(band)
		background.move_child(band,background.get_node("GroundLayer").get_index())
		var walk := Street.new()
		walk.name = "LanternWalk"
		band.add_child(walk)
		node = new()
		node.name = "Daylight"
		node.game = main
		node.street = walk
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
		node.process_priority = 5
		background.get_node("SkyLayer").add_child(node)
	node.still = reduced
	node.last_tick = -1
	if node.is_node_ready():
		node._process(0.0)

func _process(_delta: float) -> void:
	var t := fposmod(float(game._endless_time),PERIOD) if game._endless else clampf(game._campaign_elapsed / Route.CAMPAIGN_SECONDS,0,1) * 120.0
	var weather := game.get_node_or_null("WeatherCanvas/Weather")
	var tick := floori(t * 20.0)
	if last_tick != tick:
		last_tick = tick
		time = t
		_update_light()
		visibility = sun.modulate.a
		queue_redraw()
	if weather and weather.weather_name in ["Ясно","Вечер"] and weather.label:
		weather.label.text = period_name

func _update_light() -> void:
	var k := 0
	while k < KEYS.size()-2 and time > KEYS[k+1]:
		k += 1
	var f := smoothstep(KEYS[k], KEYS[k+1], time)
	period_name = "Утро" if time < 22 or time >= 138 else "День" if time < 68 else "Вечер" if time < 90 else "Ночь"
	night = lerpf(NIGHT_LEVEL[k],NIGHT_LEVEL[k+1],f)
	opacity = lerpf(SKY_DEPTH[k],SKY_DEPTH[k+1],f)
	top = PALETTES[k][0].lerp(PALETTES[k+1][0],f)
	horizon = PALETTES[k][1].lerp(PALETTES[k+1][1],f)
	var clouds: Color = PALETTES[k][2].lerp(PALETTES[k+1][2],f)
	for path in ["CloudsLayer/Clouds","HighCloudsLayer/Clouds","StormCloudsLayer/Clouds"]:
		bg.get_node(path).self_modulate = clouds
	bg.get_node("HillsLayer/Hills").self_modulate = PALETTES[k][3].lerp(PALETTES[k+1][3],f)
	var near_tint: Color = PALETTES[k][4].lerp(PALETTES[k+1][4],f)
	bg.get_node("NearLayer/Near").self_modulate = near_tint
	bg.get_node("GroundLayer/Ground").self_modulate = PALETTES[k][5].lerp(PALETTES[k+1][5],f)
	# Keep old sun in the district transition and weather calculations, but
	# replace its fixed artwork with one continuous orbit behind the clouds.
	sun.self_modulate.a = 0.0
	street.update_light(near_tint, lerpf(LAMPS[k],LAMPS[k+1],f))

func _draw() -> void:
	var weather := sky.modulate
	for y in range(0,240,4):
		var band := top.lerp(horizon,smoothstep(-12,145,y)) * weather
		draw_rect(Rect2(0,y,480,4),Color(band,opacity))
	if night > 0:
		for i in 64:
			var xy := Vector2((i*137+19)%480,(i*i*7+i*31+11)%129)
			var glint := 0.84 if still else 0.73 + sin(time*2.1+i)*0.23
			var star := Color(0.9,0.97,1.0,glint*night*visibility)
			draw_rect(Rect2(xy,Vector2.ONE),star)
			if i%9 == 0:
				draw_rect(Rect2(xy-Vector2.ONE,Vector2(3,3)),Color(star,star.a*0.24))
	if visibility <= 0.0:
		return
	# Both sides of midnight wrap to exactly the same dawn position.
	var orbit := time if time < 105 else time - PERIOD
	var phase := clampf((orbit+9.0)/104.0,0,1)
	var p := Vector2(80+phase*320,129-sin(phase*PI)*84).round()
	if still:
		p = Vector2(345,65)
	_disc(p,23,Color("ffce79").lerp(Color("fff9d5"),smoothstep(0,28,orbit)*(1-smoothstep(58,83,orbit))),visibility*(1-night),false)
	if night > 0:
		var moon := Vector2(340,61) if still else Vector2(130+(time-92)*3,57+pow((time-114)/4,2)).round()
		_disc(moon,15,Color("daefff"),visibility*night,true)

func _disc(pos: Vector2,r: int,tint: Color,amount: float,moon: bool) -> void:
	if amount <= 0:
		return
	for ring in [2.4,1.8,1.32,1.1]:
		draw_circle(pos,roundf(r*ring),Color(tint,amount*0.08))
	for y in range(-r+1,r):
		var x := roundi(sqrt(r*r-y*y))
		# Cool earthshine on the shadowed edge of the moon.
		var shade := 0
		if moon and abs(y+3)<r:
			shade = clampi(x+roundi(sqrt(r*r-(y+3)*(y+3)))-11,0,x*2)
		if shade:
			draw_rect(Rect2(pos.x-x,pos.y+y,shade,1),Color(0.26,0.35,0.61,amount*0.8))
		draw_rect(Rect2(pos.x-x+shade,pos.y+y,x*2-shade,1),Color(tint,amount))
