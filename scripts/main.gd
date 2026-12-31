extends Node2D
const U := preload("res://scripts/core/ui_style.gd")
const Layout := preload("res://scripts/core/route_layout.gd")
const Marker := preload("res://scripts/core/delivery_marker.gd")
const ReactionLines := preload("res://scripts/core/voice_reactions.gd")
var _run_reactions := ReactionLines.new()
var _run_reaction_id := ""
var _run_reaction_line := ""
var _run_reaction_time := 0.0
var _run_reaction_caption: Label
const OBSTACLE := preload("res://scenes/obstacle.tscn")
const ENVELOPE := preload("res://scenes/envelope.tscn")
const Road := preload("res://scripts/core/raised_road.gd")
const Pet := preload("res://scripts/pet.gd")
var pet := Pet.new()
var road: Node2D
var _hill_phase := 0.0
var _slip := 0.0
var _slip_shift := 0.0
const START_X := 80.0
const REQUIRED := 3
const SEGMENTS := Layout.SEGMENTS
const ENDLESS_REGIONS := [1,9,6,10,7,3,2,5,8,4]
const ENDLESS_NAMES := ["Город","Деревня","Горы","Море","Порт","Набережная","Парк","Рынок","Площадь","Вокзал"]
const ENDLESS_WEATHER := [0,1,4,2,3]
const ENDLESS_REGION_SECONDS := 38.0
const ENDLESS_WEATHER_SECONDS := 19.0
const ENDLESS_START_SPEED := 175.0
const ENDLESS_SPEED_GAIN := 2.10 # v16: 1.05 px/s per active second, before difficulty
const ENDLESS_DENSITY_SPEED := 320.0 # only a reference for spacing, not a speed cap
const ENDLESS_TIGHTEST_SPAN := 510.0
# 192000 is a common whole-number repeat of every district parallax layer.
# Rebase before float32 Vector2 coordinates lose subpixel precision.
const ENDLESS_REBASE_STRIDE := 192000.0
const ENDLESS_REBASE_AT := 240000.0
const EndlessSweep := preload("res://scripts/core/endless_sweep.gd")

var score := 0
var best := 0
var speed := 180.0
var hearts := 3
var bag := 0
var stamps := 0
var delivered := 0
var mail_collected := 0
var safe_ducks := 0
var _quest_label: Label
var _quest_completed := false
var hit_count := 0
var game_over := false
var finished := false
var status := "running"
var _chapter := 0
var _endless := false
var _route_length := 28800.0
var _campaign_elapsed := 0.0
var _entry_index := 0
var _pickup_sound_time := 0.0
var _crouch_button: Button
var _touch_actions: Dictionary = {}
var _mouse_action := ""
const CROUCH_HIT_RECT := Rect2(3,226,50,44)
var _entries: Array[Dictionary] = []
var _goals: Array[float] = []
var _goal_marks: Array[Node2D] = []
var _invulnerability := 0.0
var _next_batch := 0.0
var _endless_time := 0.0
var _endless_world_offset := 0.0
var _endless_region := 0
var _endless_weather_step := 0
var _endless_next_region_time := ENDLESS_REGION_SECONDS
var _endless_next_weather_time := ENDLESS_WEATHER_SECONDS
var _endless_batch_index := 0
var _endless_signs := 0
var _endless_next_mail_batch := 0
var _obs_deck: Array[int] = []
var _endless_zone_banner: Label
var _endless_zone_time := 0.0
var _rng := RandomNumberGenerator.new()
var _leaving := false
var _checkpoint: Dictionary = {}
var _hud: Control
var _modal: Control
var _score_label: Label
var _route_label: Label
var _bag_label: Label
var _stamp_label: Label
var _hearts_label: Label
var _feedback_label: Label
var _next_label: Label
var _progress_bar: ProgressBar
var _pause_button: Button
var _jump_area: Label
var _feedback_time := 0.0
var _dialogue_queue: Array[int] = []
var _dialogue_done: Callable

@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera2D
@onready var ground_body: StaticBody2D = $GroundBody
@onready var objects: Node2D = $Objects
@onready var chrome: Control = $UI/Chrome
@onready var voice: AudioStreamPlayer = $Speech
@onready var weather = $WeatherCanvas/Weather

func _ready() -> void:
	_chapter = GameData.route
	_endless = GameData.mode == "endless"
	_route_length = GameData.campaign_length()
	speed = ENDLESS_START_SPEED*GameData.speed_multiplier() if _endless else GameData.CAMPAIGN_START_SPEED
	hearts = GameData.max_health()
	best = GameData.endless_best if _endless else GameData.records[_chapter]
	player.position = Vector2(START_X, 222)
	player.speed = speed
	$CoinSfx.bus = "Эффекты"
	$CoinSfx.volume_db = -4.0
	$HitSfx.bus = "Эффекты"
	player.get_node("JumpSfx").bus = "Эффекты"
	voice.bus = "Реплики"
	var scenery := "res://scripts/chapter_environment.gd"
	if not _endless and ResourceLoader.exists(scenery):
		var environment: GDScript = load(scenery)
		environment.apply_to(self,GameData.scenery_id(_chapter),GameData.reduced_motion)
	weather.configure(-1 if _endless else _chapter, GameData.reduced_motion)
	_build_hud()
	if _endless:
		_apply_endless_region()
		_endless_zone_banner = U.label(_hud,Rect2(102,78,276,33),"",15,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		_endless_zone_banner.add_theme_color_override("font_outline_color",Color("#182934"))
		_endless_zone_banner.add_theme_constant_override("outline_size",4)
		_endless_zone_banner.visible=false
		_announce_endless_region()
	_rng.seed = GameData.run_seed if GameData.run_seed != 0 else int(Time.get_ticks_usec())
	if _endless:
		# Infinite horizontal floor: no finite static ground edge to outrun
		# once unrestricted motion covers hundreds of pixels per tick.
		var floor_shape := WorldBoundaryShape2D.new()
		floor_shape.normal = Vector2.UP
		floor_shape.distance = 15.0 # original 30px ground centered at y=255
		ground_body.get_node("CollisionShape2D").shape = floor_shape
		player.physics_advanced.connect(_sweep_endless_step)
		_next_batch = START_X + 160
		_extend_endless(START_X + 1100)
	else:
		var track: Dictionary = Layout.campaign(_chapter, _route_length, _rng.seed)
		_entries.assign(track.entries)
		_goals.assign(track.goals)
		_spawn_campaign_from(START_X - 1)
	if GameData.route_difficulty==2:
		road = Road.new()
		road.ground = $ParallaxBackground/GroundLayer/Ground
		road.runner = player
		road.phase = _hill_phase
		road.z_index = -2
		road.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(road)
	pet.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(pet)
	pet.configure(GameData.pet_id,"run")
	pet.position = Vector2(START_X-29,240)
	_make_checkpoint(START_X)
	if not _endless and GameData.resume_route and GameData.can_resume(_chapter):
		_checkpoint = GameData.route_checkpoint.duplicate(true)
		_restore_checkpoint()
		_feedback("Продолжаем сохранённый маршрут",3)
		return
	_update_hud()
	if not _endless and not GameData.skip_intro:
		var intro: Array[int] = []
		intro.assign([0, 1, 2] if _chapter == 0 else [0])
		_show_dialogue(intro, _resume_run)
	else:
		_resume_run()
	if not _endless and _chapter == 0:
		_feedback("Прыжок — косновение · под навесом пригнитесь", 5)

func _rise(x: float) -> float:
	return Road.rise(x+_hill_phase) if GameData.route_difficulty==2 else 0.0

func _pace_step(delta: float) -> void:
	# A quick forward slip on impact; the small lead then settles back
	# to zero. Temporal checkpoints and the 120-second race stay aligned.
	_slip=maxf(0.0,_slip-delta)
	var old_shift:=_slip_shift
	_slip_shift=11.0*pow(sin(PI*_slip/0.74),2.0) if _slip>0.0 else 0.0
	var actual:=speed+(_slip_shift-old_shift)/maxf(0.0001,delta)
	player.speed=actual
	player.visual.rotation = -0.21*_slip_shift/11.0 if not GameData.reduced_motion else 0.0
	var next_x:=player.position.x+actual*delta
	for obj in objects.get_children():
		if obj.is_in_group("obstacles") and obj.kind==Layout.BOARD:
			obj.roll_before_step(next_x)
			obj.position.y = 235.0+_rise(obj.position.x)
	# Shift the supporting surface and the runner together; jump height
	# remains relative to the same terrain used for pickups and colliders.
	var surface:=255.0+_rise(next_x)
	player.position.y += surface-ground_body.position.y
	ground_body.position.y=surface
	ground_body.position.x=next_x
	MusicManager.set_run_speed(actual,ENDLESS_START_SPEED*GameData.speed_multiplier() if _endless else GameData.CAMPAIGN_START_SPEED)

func _physics_process(delta: float) -> void:
	# Exactly 120 seconds of active gameplay across difficulty choices.
	# Midpoint integration matches the analytically placed time gates.
	if status!="running" or _leaving or get_tree().paused: return
	if _endless:
		_rebase_endless_world()
		_update_endless(delta)
		_pace_step(delta)
		var destination: float = player.position.x + player.speed*delta
		# Predict the physics destination so even an extreme horizontal step
		# cannot outrun the spawn horizon; the floor itself is infinite.
		_extend_endless(destination + maxf(1050.0, speed*1.1))
		return
	var next_t:=minf(GameData.CAMPAIGN_SECONDS,_campaign_elapsed+delta)
	speed=GameData.campaign_speed_at((_campaign_elapsed+next_t)*0.5)
	_pace_step(delta)
	_campaign_elapsed=next_t

func _process(delta: float) -> void:
	if status != "running" or _leaving or get_tree().paused:
		return
	camera.position.x = player.position.x + 160.0
	ground_body.position.x = player.position.x
	var px:=player.position.x
	pet.follow(delta, Vector2(px-29.0,240.0+_rise(px-29.0)),player.speed,maxf(0.0,222.0+_rise(px)-player.position.y),player.crouching or _slip>0.0,not voice.playing and _run_reaction_time<=0.0 and _feedback_time<=0.0)
	_pickup_sound_time = maxf(0.0,_pickup_sound_time-delta)
	if is_instance_valid(_crouch_button):
		_crouch_button.set_pressed_no_signal(player.crouching)
	if _invulnerability > 0.0:
		_invulnerability = maxf(0.0, _invulnerability - delta)
		player.visual.modulate.a = 0.6 if GameData.reduced_motion else (0.42 if int(_invulnerability * 10.0) % 2 == 0 else 1.0)
	else:
		player.visual.modulate.a = 1.0

	for obs in get_tree().get_nodes_in_group("obstacles"):
		if not obs.feint and Layout.is_duck_kind(obs.kind) and player.crouching and absf(obs.position.x-player.position.x) <= 28:
			obs.ducked = true
		if not obs.scored and obs.position.x < player.position.x - 42.0:
			obs.scored = true
			score += 1
			if not obs.feint and Layout.is_duck_kind(obs.kind) and obs.ducked and not obs.hit_player:
				safe_ducks += 1
				_feedback("Отлично! Увернулись от ястреба" if obs.kind==Layout.HAWK else "Отлично! Навес пройден безопасно",1.5)

		if obs.position.x < player.position.x - 300:
			obs.queue_free()
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if pickup.position.x < player.position.x - 300:
			pickup.queue_free()

	if not _endless:
		_extend_campaign(player.position.x+1050.0)
		_check_gate()
	if not player.crouching:
		for obs in get_tree().get_nodes_in_group("obstacles"):
			var dx: float=obs.position.x-player.position.x
			if obs.kind==Layout.HAWK and not obs.feint and dx>25.0 and dx<=maxf(395.0,speed*0.75 if _endless else 0.0):
				_feedback("Ястреб пикирует! Удерживайте «Пригнуться»",0.4)
				break
			if _feedback_time<=0 and obs.kind==Layout.OVERHEAD and dx>35.0 and dx<maxf(235.0,speed*0.65 if _endless else 0.0):
				_feedback("Навес впереди! Удерживайте «Пригнуться»",1.4)
				break
	if _feedback_time > 0:
		_feedback_time = maxf(0.0, _feedback_time - delta)
		_feedback_label.visible = _feedback_time > 0
	_update_hud()
	if _run_reaction_time > 0.0:
		_run_reaction_time = maxf(0.0, _run_reaction_time - delta)
		if _run_reaction_time <= 0.0:
			_run_reaction_caption.visible = false

func _build_hud() -> void:
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome.add_child(_hud)
	U.panel(_hud, Rect2(5, 3, 470, 36), Color(0.06, 0.13, 0.19, 0.94))
	_route_label = U.label(_hud, Rect2(11, 3, 188, 15), "", 11, U.GOLD)
	_score_label = U.label(_hud, Rect2(11,18,112,14),"",10)
	_bag_label = U.label(_hud, Rect2(125,18,95,14),"",10)
	_stamp_label = U.label(_hud, Rect2(222,18,65,14),"",10)
	_hearts_label = U.label(_hud, Rect2(200,3,99,15),"",11, Color("#ffd4d6"), HORIZONTAL_ALIGNMENT_CENTER)
	_crouch_button=U.button(_hud,Rect2(12,236,32,32),"↓",func(): pass,false,17)
	_crouch_button.name="CrouchButton"
	_crouch_button.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_crouch_button.toggle_mode=true
	_crouch_button.tooltip_text="Удерживайте для пригибания"
	for state in ["normal","hover","focus","disabled"]:
		_crouch_button.add_theme_stylebox_override(state,U.box(Color("#234658"),Color("#a5beba"),16,1))
	_crouch_button.add_theme_stylebox_override("pressed",U.box(U.GOLD,Color("#fff4df"),16,1))
	_crouch_button.add_theme_color_override("font_pressed_color",U.DARK)
	U.label(_hud,Rect2(49,248,76,18),"Пригнуться",9,U.TEXT).add_theme_color_override("font_shadow_color",U.DARK)
	var weather_label: Label = $UI/WeatherLabel
	weather_label.reparent(_hud)
	weather_label.position = Vector2(301,3)
	weather_label.size = Vector2(110,15)
	_next_label = U.label(_hud, Rect2(289,18,123,14),"",9, U.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_pause_button = U.button(_hud, Rect2(417,5,55,28),"Пауза",_pause_run,false,10)
	_pause_button.name = "PauseButton"
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0
	_progress_bar.max_value = 100
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_bar.add_theme_stylebox_override("background", U.box(Color("#345063"), Color("#577282"), 2, 0))
	_progress_bar.add_theme_stylebox_override("fill", U.box(U.GOLD, U.GOLD, 2, 0))
	_hud.add_child(_progress_bar)
	_progress_bar.position = Vector2(10,34)
	_progress_bar.size = Vector2(460, 3)
	_progress_bar.visible = not _endless
	_feedback_label = U.label(_hud, Rect2(58,43,364,31), "", 11, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_feedback_label.add_theme_color_override("font_outline_color", Color("#152c3b"))
	_feedback_label.add_theme_constant_override("outline_size", 4)
	_feedback_label.visible = false
	_run_reaction_caption = U.label(_hud, Rect2(74, 112 if _endless else 74, 332, 18), "", 11, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_run_reaction_caption.name = "SakuraRunCaption"
	_run_reaction_caption.add_theme_color_override("font_outline_color", Color("#152c3b"))
	_run_reaction_caption.add_theme_constant_override("outline_size", 4)
	_run_reaction_caption.visible = false
	# This unobtrusive hint remains an input-transparent area: all of the playfield jumps.
	_jump_area = U.label(_hud, Rect2(320, 247, 151, 17), "Коснитесь — прыжок", 10, Color("#fff4df"), HORIZONTAL_ALIGNMENT_RIGHT)
	_jump_area.add_theme_color_override("font_outline_color", Color("#20394b"))
	_jump_area.add_theme_constant_override("outline_size", 4)
	_quest_label = U.label(_hud,Rect2(135,244,180,22),"",9,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	_quest_label.add_theme_color_override("font_outline_color",Color("#20394b"))
	_quest_label.add_theme_constant_override("outline_size",4)
	_quest_label.visible = true

func _update_hud() -> void:
	_route_label.text = "Безлимит · %s" % ENDLESS_NAMES[_endless_region % ENDLESS_NAMES.size()] if _endless else "%d. %s" % [_chapter + 1, GameData.LEVELS[_chapter].name]
	_score_label.text = "Очки: %d" % score
	_bag_label.text = "Письма: %d" % bag if _endless else "Письма: %d/%d" % [bag, REQUIRED]
	_stamp_label.text = "Марки: %d" % stamps
	_hearts_label.text = "♥".repeat(hearts) + "♡".repeat(maxi(0, GameData.max_health()-hearts))
	if _endless:
		_next_label.text = "Темп ×%.1f" % (speed/(ENDLESS_START_SPEED*GameData.speed_multiplier()))
		_quest_label.text = "Зона %d · Рекорд: %d" % [_endless_region+1,maxi(score,best)]
	else:
		var remaining:=ceili(maxf(0.0,GameData.CAMPAIGN_SECONDS-_campaign_elapsed))
		_next_label.text="Адрес %d/%d · %d:%02d"%[mini(SEGMENTS,delivered+1),SEGMENTS,floori(remaining/60.0),remaining%60]
		_progress_bar.value=clampf(_campaign_elapsed/GameData.CAMPAIGN_SECONDS*100.0,0.0,100.0)
		_quest_label.text = _quest_status()

func _feedback(message: String, seconds: float = 2.0) -> void:
	_feedback_label.text = message
	_feedback_label.visible = true
	_feedback_time = seconds

func _spawn_entry(entry: Dictionary) -> void:
	if entry.kind == "hazard":
		var obs = OBSTACLE.instantiate()
		obs.kind = int(entry.obstacle)
		var y: float = [222.0, 230.0, 226.0, 227.0, 235.0, 228.0, 200.0, 200.0, 235.0][obs.kind]
		obs.position = Vector2(float(entry.x), y+_rise(float(entry.x)))
		obs.feint = bool(entry.get("feint",false))
		obs.plaque = str(entry.get("plaque",""))
		if _endless and obs.kind==Layout.OVERHEAD and _endless_signs<Layout.SIGNATURES.size():
			obs.plaque = Layout.SIGNATURES[_endless_signs]
			_endless_signs += 1
		obs.target_player=player
		objects.add_child(obs)
		# The endless runner uses continuous swept contact, not discrete Area2D
		# signals which can tunnel at unrestricted speeds. Campaign is unchanged.
		if not _endless:
			obs.body_entered.connect(_on_obstacle_hit.bind(obs))
	else:
		var pickup = ENVELOPE.instantiate()
		pickup.kind = str(entry.kind)
		pickup.manual_collection = _endless
		pickup.position = Vector2(float(entry.x), float(entry.y)+_rise(float(entry.x)))
		objects.add_child(pickup)
		pickup.collected.connect(_on_pickup)

func _spawn_campaign_from(start_x: float) -> void:
	# Remove removed objects immediately from tree rather than waiting until
	# queued_free and accidentally processing stale collision/group events.
	for child in objects.get_children():
		objects.remove_child(child)
		child.queue_free()
	_goal_marks.clear()
	_entry_index = 0
	while _entry_index < _entries.size() and float(_entries[_entry_index].x) <= start_x + 18.0:
		_entry_index += 1
	_extend_campaign(start_x + 1050.0)
	for i in _goals.size():
		var mark: Node2D = Marker.new()
		mark.number = i + 1
		mark.position = Vector2(_goals[i], 240+_rise(_goals[i]))
		objects.add_child(mark)
		mark.set_completed(i < delivered)
		_goal_marks.append(mark)

func _extend_campaign(until_x: float) -> void:
	while _entry_index < _entries.size() and float(_entries[_entry_index].x) <= until_x:
		_spawn_entry(_entries[_entry_index])
		_entry_index += 1

func _extend_endless(until_x: float) -> void:
	while _next_batch < until_x:
		if _obs_deck.is_empty():
			_obs_deck.assign(range(Layout.OBSTACLE_TYPES))
			# Fisher-Yates uses the run RNG, not global random state.
			for i in range(_obs_deck.size()-1,0,-1):
				var j := _rng.randi_range(0,i)
				var tmp := _obs_deck[i]
				_obs_deck[i] = _obs_deck[j]
				_obs_deck[j] = tmp
		var kind: int = _obs_deck.pop_back()
		var span := endless_batch_span(speed)
		# One letter every 2–4 slots, never stacked with a hazard. Overhead
		# obstruction + optional stamps cannot compete for the same input.
		var has_mail := _endless_batch_index >= _endless_next_mail_batch
		if has_mail:
			# Sparse even at top speed; random interval keeps replays fresh.
			_endless_next_mail_batch = _endless_batch_index + (2 if _endless_batch_index < 6 else _rng.randi_range(3,4))
		for entry in Layout.endless_batch(_next_batch,_rng,kind,has_mail,span,true):
			_spawn_entry(entry)
		_next_batch += span
		_endless_batch_index += 1

func endless_speed_at(seconds: float) -> float:
	return (ENDLESS_START_SPEED+maxf(0.0,seconds)*ENDLESS_SPEED_GAIN)*GameData.speed_multiplier()

func endless_batch_span(current_speed: float) -> float:
	# Preserve the v16 distance density up to the old top speed. Beyond it,
	# retain a minimum reaction interval and avoid piling up impossible
	# consecutive inputs while the actual velocity keeps increasing.
	var multiplier := GameData.speed_multiplier()
	var old_density := lerpf(760.0,ENDLESS_TIGHTEST_SPAN,clampf((current_speed/multiplier-ENDLESS_START_SPEED)/(ENDLESS_DENSITY_SPEED-ENDLESS_START_SPEED),0.0,1.0))
	# Preserve each difficulty’s tightest pre-v17 interval.
	var min_batch_seconds := ENDLESS_TIGHTEST_SPAN/(ENDLESS_DENSITY_SPEED*multiplier)
	return maxf(old_density,current_speed*min_batch_seconds)/1.2

func _rebase_endless_world() -> void:
	if player.position.x < ENDLESS_REBASE_AT: return
	var shift := floorf(player.position.x/ENDLESS_REBASE_STRIDE)*ENDLESS_REBASE_STRIDE
	_endless_world_offset += shift
	player.position.x -= shift
	ground_body.position.x -= shift
	camera.position.x -= shift
	_next_batch -= shift
	for child in objects.get_children():
		child.position.x -= shift

func _sweep_endless_step(from: Vector2, to: Vector2, crouched: bool) -> void:
	if not _endless or status!="running": return
	var half_size := Vector2(10.0,9.0 if crouched else 18.0)
	var center_offset := Vector2(2.0,9.0 if crouched else 0.0)
	var a := from+center_offset
	var b := to+center_offset
	var contacts: Array[Dictionary] = []
	for obs in get_tree().get_nodes_in_group("obstacles"):
		if obs.is_queued_for_deletion() or obs.hit_player or obs.feint: continue
		if not obs.feint and Layout.is_duck_kind(obs.kind) and crouched and minf(from.x,to.x)<=obs.position.x+28 and maxf(from.x,to.x)>=obs.position.x-28:
			obs.ducked = true
		var box: Rect2 = obs.endless_contact_rect()
		var t := EndlessSweep.contact_time(a,b,box,half_size)
		if t!=INF:
			contacts.append({"time":t,"hazard":true,"node":obs})
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if pickup.is_queued_for_deletion() or pickup._taken: continue
		var box: Rect2 = pickup.endless_contact_rect()
		var t := EndlessSweep.contact_time(a,b,box,half_size)
		if t!=INF:
			contacts.append({"time":t,"hazard":false,"node":pickup})
	contacts.sort_custom(func(x,y): return x.time<y.time)
	for contact in contacts:
		if status!="running": break
		if contact.hazard:
			_on_obstacle_hit(player,contact.node)
		else:
			contact.node.collect()

func _update_endless(delta: float) -> void:
	_endless_time += delta
	# Active physics time, no ceiling; pause does not advance this clock.
	speed = endless_speed_at(_endless_time)
	if _endless_time >= _endless_next_region_time:
		_endless_next_region_time += ENDLESS_REGION_SECONDS
		_endless_region += 1
		_on_enter_endless_region()
		_apply_endless_region(true)
		_announce_endless_region()
	if _endless_time >= _endless_next_weather_time:
		_endless_next_weather_time += ENDLESS_WEATHER_SECONDS
		_endless_weather_step += 1
		_apply_endless_weather()
	if _endless_zone_time > 0:
		_endless_zone_time = maxf(0.0,_endless_zone_time-delta)
		_endless_zone_banner.visible = _endless_zone_time>0

func _on_enter_endless_region() -> void:
	score += 20
	GameData.save_record(score)


func _apply_endless_region(blend: bool = false) -> void:
	var district: int = ENDLESS_REGIONS[_endless_region % ENDLESS_REGIONS.size()]
	var scenery := "res://scripts/chapter_environment.gd"
	if ResourceLoader.exists(scenery):
		var environment: GDScript = load(scenery)
		if blend:
			environment.transition_to(self,district,GameData.reduced_motion,2.8)
		else:
			environment.apply_to(self,district,GameData.reduced_motion)
	_apply_endless_weather()

func _apply_endless_weather() -> void:
	var district: int = ENDLESS_REGIONS[_endless_region % ENDLESS_REGIONS.size()]
	var mood: int = ENDLESS_WEATHER[_endless_weather_step % ENDLESS_WEATHER.size()]
	if weather.has_method("configure_endless"):
		weather.configure_endless(district,mood,GameData.reduced_motion)
	else:
		weather.configure(-1,GameData.reduced_motion)

func _announce_endless_region() -> void:
	if not is_instance_valid(_endless_zone_banner): return
	_endless_zone_banner.text = "Зона %d · %s" % [_endless_region+1,ENDLESS_NAMES[_endless_region % ENDLESS_NAMES.size()]]
	if _endless_region>0: _endless_zone_banner.text += " +20"
	_endless_zone_banner.visible = true
	_endless_zone_time = 2.5

func _on_pickup(kind: String) -> void:
	if status != "running":
		return
	if kind == "stamp":
		stamps += 1
		score += 5
		_feedback("Редкая марка! +5 очков")
	else:
		bag += 1
		mail_collected += 1
		score += 2
		if _endless and bag >= REQUIRED:
			bag -= REQUIRED
			delivered += 1
			score += 15
			_feedback("Письма отправлены! +15 очков")
	if _pickup_sound_time <= 0.0:
		$CoinSfx.volume_db = -3.0 if kind == "stamp" else -6.0
		$CoinSfx.play()
		_pickup_sound_time = 0.44
	if kind == "stamp" and player.visual.has_method("show_emotion"):
		player.visual.show_emotion("happy")
	_update_hud()

func _on_obstacle_hit(body: Node2D, obstacle: Node2D = null) -> void:
	if body == player and obstacle != null:
		if obstacle.feint or obstacle.hit_player: return
		obstacle.hit_player = true
		if obstacle.kind==Layout.PUDDLE and status=="running":
			_slip=0.74
			_feedback("Скользко!",0.64)
			obstacle.splash()
			return
	if status != "running" or body != player or _invulnerability > 0:
		return
	hearts -= 1
	hit_count += 1
	# A delivery/checkpoint never gives back hearts. Persist remaining
	# route health even if the player leaves the app after taking damage.
	if not _endless and not _checkpoint.is_empty():
		_checkpoint.hearts=maxi(0,hearts)
		_checkpoint.hits=hit_count
		if delivered>0:
			if hearts<=0:
				if GameData.can_resume(_chapter):
					GameData.route_checkpoint.clear()
					GameData.save_progress()
			else: GameData.store_checkpoint(_checkpoint)
	_invulnerability = 1.75
	$HitSfx.play()
	if player.visual.has_method("show_emotion"): player.visual.show_emotion("hurt")
	if hearts <= 0:
		_fail(false)
	else:
		_feedback("Осторожнее! Осталось сердец: %d" % hearts)
		_play_run_reaction("hit")
	_update_hud()

# Interruptible one-speaker playback. A death is never drowned out by a
# previous hit, and dialogue/pause/navigation all clear this same player.
func _play_run_reaction(kind: String) -> void:
	var choices: Array = ReactionLines.HIT if kind == "hit" else ReactionLines.DEATH
	var reaction: Dictionary = _run_reactions.next_line(kind, choices)
	var clip: AudioStream = ReactionLines.clip_for(reaction)
	var voice_enabled := GameData.voice_volume > 0.0 and clip != null
	voice.stop()
	voice.stream = clip if voice_enabled else null
	_run_reaction_id = reaction.id
	_run_reaction_line = reaction.line
	_run_reaction_time = maxf(1.8, clip.get_length()+0.25) if clip != null else 2.5
	if voice_enabled:
		voice.play()
	if kind == "hit":
		_run_reaction_caption.text = reaction.line
		_run_reaction_caption.visible = GameData.subtitles or not voice_enabled

func _clear_run_reaction() -> void:
	_run_reaction_id = ""
	_run_reaction_line = ""
	_run_reaction_time = 0.0
	if is_instance_valid(_run_reaction_caption):
		_run_reaction_caption.visible = false

func _check_gate() -> void:
	if delivered >= SEGMENTS: return
	var gate_time:=float(delivered+1)*GameData.CAMPAIGN_GATE_SECONDS
	if _campaign_elapsed+0.0001<gate_time or player.position.x<_goals[delivered]-12.0:
		return
	if bag < REQUIRED:
		_fail(true)
		return
	bag -= REQUIRED
	delivered += 1
	score += 25
	_goal_marks[delivered - 1].set_completed(true)
	$CoinSfx.volume_db = -2.0
	$CoinSfx.play()
	if player.visual.has_method("show_emotion"): player.visual.show_emotion("celebrate")
	_update_hud()
	_feedback("Письма доставлены! +25 · контрольная точка", 3)
	if delivered == SEGMENTS:
		_complete()
		return
	_make_checkpoint(_goals[delivered - 1])
	GameData.store_checkpoint(_checkpoint)
	var conversations := [
		[[4],[5],[6]],
		[[4,5],[1,2],[6]],
		[[4,5],[6],[1,2]],
		[[4],[5],[1,6]],
		[[1,2],[4,5],[6]],
		[[4,5],[1,2],[6]],
		[[4,5],[1,2],[6]],
		[[4,5],[1,2],[6]],
		[[4],[1,2],[5,6]],
		[[4],[1,2],[5,6]]
	]
	var indices: Array[int] = []
	indices.assign(conversations[_chapter][delivered-1])
	if not indices.is_empty(): _show_dialogue(indices,_resume_run)

func _make_checkpoint(x: float) -> void:
	_checkpoint = {"x":x, "elapsed":float(delivered)*GameData.CAMPAIGN_GATE_SECONDS, "score":score, "bag":bag, "stamps":stamps, "delivered":delivered, "hearts":hearts, "hits":hit_count,"letters":mail_collected,"ducks":safe_ducks}

func _restore_checkpoint() -> void:
	if _endless or hearts<=0:
		_restart()
		return
	_close_modal()
	score = int(_checkpoint.score)
	bag = int(_checkpoint.bag)
	stamps = int(_checkpoint.stamps)
	delivered = int(_checkpoint.delivered)
	hit_count = maxi(hit_count,int(_checkpoint.hits))
	mail_collected = int(_checkpoint.get("letters",delivered*REQUIRED))
	safe_ducks = int(_checkpoint.get("ducks",0))
	hearts = mini(hearts,mini(GameData.max_health(),int(_checkpoint.hearts)))
	if hearts<=0:
		_restart()
		return
	_campaign_elapsed=float(_checkpoint.get("elapsed",delivered*GameData.CAMPAIGN_GATE_SECONDS))
	speed=GameData.campaign_speed_at(_campaign_elapsed)
	player.speed=speed
	player.dead = false
	_slip=0.0
	_slip_shift=0.0
	player.visual.rotation=0.0
	var floor_offset:=_rise(float(_checkpoint.x))
	ground_body.position.y=255.0+floor_offset
	player.position = Vector2(float(_checkpoint.x), 222+floor_offset)
	player.velocity = Vector2.ZERO
	player.reset_input()
	camera.position.x = player.position.x + 160
	ground_body.position.x = player.position.x
	_spawn_campaign_from(player.position.x)
	_invulnerability = 1.0
	_feedback("Маршрут продолжен с контрольной точки", 3)
	_resume_run()

func _open_modal(kind: String) -> Control:
	_close_modal()
	status = kind
	pet.hush()
	MusicManager.reset_tempo()
	player.reset_input()
	_touch_actions.clear()
	_mouse_action=""
	get_tree().paused = true
	_modal = Control.new()
	_modal.name = "Overlay"
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	chrome.add_child(_modal)
	_modal.position = Vector2.ZERO
	_modal.size = Vector2(480, 270)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.05, 0.09, 0.67)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(shade)
	shade.size = Vector2(480, 270)
	return _modal

func _close_modal() -> void:
	voice.stop()
	voice.stream = null
	_clear_run_reaction()
	if is_instance_valid(_modal):
		chrome.remove_child(_modal)
		_modal.queue_free()
		_modal = null

func _resume_run() -> void:
	_close_modal()
	game_over = false
	status = "running"
	player.dead = false
	player.reset_input()
	get_tree().paused = false
	_update_hud()

func _pause_run() -> void:
	if _endless and status=="running": GameData.save_record(score)
	if status != "running":
		return
	var m := _open_modal("pause")
	U.panel(m, Rect2(92, 72, 296, 152))
	U.label(m, Rect2(102, 81, 276, 23), "Маршрут на паузе", 18, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(m, Rect2(102, 107, 276, 15), "Очки: %d   •   Марки: %d" % [score, stamps], 11, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	if not _endless: U.label(m, Rect2(102, 121, 276, 15), _quest_status(),10,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	U.button(m, Rect2(108, 137, 264, 34), "Продолжить", _resume_run, true, 14)
	U.button(m, Rect2(108, 177, 128, 33), "Заново", _restart, false, 12)
	U.button(m, Rect2(244, 177, 128, 33), "Главное меню", _return_to_menu, false, 12)

func _show_dialogue(lines: Array[int], after: Callable) -> void:
	_dialogue_queue.assign(lines)
	_dialogue_done = after
	_next_dialogue()

func _next_dialogue() -> void:
	if _dialogue_queue.is_empty():
		var after := _dialogue_done
		_close_modal()
		after.call()
		return
	var line := int(_dialogue_queue.pop_front())
	var dialogue: Array = GameData.DIALOGUES[_chapter][line]
	var m := _open_modal("dialogue")
	U.panel(m, Rect2(19, 120, 442, 139))
	var speaker: String = dialogue[0]
	var words: String = dialogue[1]
	# Use unique illustrated NPC portraits when the chapter art is present.
	var portrait_key: String = {"Сакура": "sakura", "Начальница почты":"supervisor", "Садовник":"gardener", "Смотритель":"caretaker", "Пассажирка":"passenger","Пекарь":"baker","Врач":"doctor","Капитан":"captain","Мэр":"mayor"}.get(speaker, "sakura")
	var emotion_key := _dialogue_emotion(line)
	# Use illustrator-provided expressions with semantic synonyms where
	# appropriate; neutral original remains the safety fallback.
	if portrait_key in ["supervisor","gardener","caretaker","passenger"] and emotion_key in ["approving","relieved","happy"]:
		emotion_key = "happy"
	elif portrait_key == "doctor" and emotion_key in ["happy","relieved"]:
		emotion_key = "relieved"
	elif portrait_key == "baker" and line == 1:
		emotion_key = "surprised"
	elif portrait_key == "captain" and line == 1:
		emotion_key = "surprised"
	var emotion_path := "res://assets/portraits/%s_%s.png" % [portrait_key,emotion_key]
	var portrait_path := emotion_path if ResourceLoader.exists(emotion_path) else "res://assets/portraits/%s.png" % portrait_key
	if ResourceLoader.exists(portrait_path):
		var face := Sprite2D.new()
		face.texture = load(portrait_path)
		face.scale = Vector2.ONE * 0.88
		face.position = Vector2(66, 173)
		m.add_child(face)
	elif speaker == "Сакура":
		var portrait := Sprite2D.new()
		var atlas: Texture2D = load("res://assets/sakura/sakura_right.png")
		var frame := AtlasTexture.new()
		frame.atlas = atlas
		frame.region = Rect2(0, 0, 256, 256)
		portrait.texture = frame
		portrait.scale = Vector2.ONE * 0.32
		portrait.position = Vector2(68, 180)
		m.add_child(portrait)
	else:
		U.panel(m, Rect2(34, 147, 66, 53), Color("#35566b"))
		U.label(m, Rect2(37, 149, 60, 49), "Почта\nгорода", 10, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(m, Rect2(110, 127, 338, 21), speaker, 14, U.GOLD)
	U.label(m, Rect2(110, 151, 335, 57), words, 13)
	var file: String = "res://assets/voices/c%d_%02d.ogg" % [_chapter + 1, line + 1]
	if ResourceLoader.exists(file):
		voice.stream = load(file)
		voice.play()
		if not GameData.subtitles and GameData.voice_volume > 0:
			# With audio active, let players choose voice-only; still provide replay.
			for n in m.get_children():
				if n is Label and n.text == words:
					n.text = "Прослушайте реплику."
	U.button(m, Rect2(27, 218, 109, 32), "Пропустить", _skip_dialogue, false, 11)
	U.button(m, Rect2(140, 218, 126, 32), "Повторить", func():
		if voice.stream and ResourceLoader.exists(file): voice.play()
	, false, 11)
	U.button(m, Rect2(271, 218, 177, 32), "Далее", _next_dialogue, true, 12).name = "NextDialogue"

func _skip_dialogue() -> void:
	_dialogue_queue.clear()
	_next_dialogue()

func _complete() -> void:
	finished = true
	game_over = true
	_quest_completed = _quest_success()
	if _quest_completed:
		score += 40
	var medal := 3 if stamps >= 5 else (2 if stamps >= 2 or hit_count == 0 else 1)
	GameData.finish_route(_chapter, score, medal, true, delivered, stamps,_quest_completed)
	var outro: Array[int] = []
	outro.assign([2,3] if _chapter == 3 else [3])
	_show_dialogue(outro, _show_results.bind(medal))

func _show_results(medal: int) -> void:
	var m := _open_modal("result")
	U.panel(m, Rect2(58, 57, 364, 173))
	U.label(m, Rect2(69, 68, 342, 24), "Все письма доставлены!", 18, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var medal_word: String = ["", "Бронза", "Серебро", "Золото"][medal]
	U.label(m, Rect2(74, 99, 332, 22), "%s · %d очков · +12 монет" % [medal_word, score], 15, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(m, Rect2(74, 124, 332, 19), "%d адреса · %d марок · %d ошибок" % [SEGMENTS, stamps, hit_count], 11, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(m, Rect2(74, 145, 332, 15), "Задание выполнено! +40" if _quest_completed else "Дополнительное задание не завершено",10,U.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	U.label(m, Rect2(74, 160, 332, 15), "%s · %d опыта" % [GameData.rank_name(),GameData.xp], 10, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	if _chapter < GameData.LEVELS.size()-1:
		U.button(m, Rect2(75, 179, 166, 35), "Дальше", _next_route, true, 12)
	else:
		U.button(m, Rect2(75, 179, 166, 35), "Новый маршрут", _new_endless, true, 12)
	U.button(m, Rect2(247, 179, 158, 35), "Главное меню", _return_to_menu, false, 12)

func _fail(missing_letters: bool) -> void:
	player.dead = true
	game_over = true
	if _endless:
		GameData.save_record(score)
	var m := _open_modal("failed")
	U.panel(m, Rect2(56, 52 if not missing_letters else 72, 368, 176 if not missing_letters else 156))
	var title := "Не хватило писем" if missing_letters else "Сердца закончились"
	U.label(m, Rect2(67, 58 if not missing_letters else 80, 346, 25), title, 17, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var description := "Нужно %d письма, собрано: %d.\nПопробуйте этот участок снова." % [REQUIRED, bag] if missing_letters else "Очки: %d  ·  Марки: %d\n%s" % [score, stamps, "Рекорд: %d · Зон: %d · +%d монет" % [GameData.endless_best,_endless_region+1,GameData.run_earnings] if _endless else "Начните карту заново."]
	U.label(m, Rect2(72, 84 if not missing_letters else 109, 336, 38 if not missing_letters else 45), description, 12, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	if not missing_letters:
		_play_run_reaction("death")
		if GameData.subtitles or not voice.playing:
			U.label(m, Rect2(72, 125, 336, 30), _run_reaction_line, 11, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER).name = "SakuraDeathCaption"
	var can_retry := missing_letters and not _endless and hearts>0
	U.button(m, Rect2(72,158,336,31),"С контрольной точки" if can_retry and delivered>0 else ("Повторить участок" if can_retry else "Начать заново"),_restore_checkpoint if can_retry else _restart,true,12)
	U.button(m, Rect2(72, 194, 163, 27), "Заново", _restart, false, 11)
	U.button(m, Rect2(242, 194, 166, 27), "Главное меню", _return_to_menu, false, 11)

func _next_route() -> void:
	GameData.configure_run("story", _chapter + 1)
	_change("res://scenes/main.tscn")

func _new_endless() -> void:
	GameData.configure_run("endless")
	_change("res://scenes/main.tscn")

func _restart() -> void:
	GameData.configure_run(GameData.mode, _chapter, true)
	_change("res://scenes/main.tscn")

func _return_to_menu() -> void:
	if _endless:
		GameData.save_record(score)
	_change("res://scenes/main_menu.tscn")

func _change(path: String) -> void:
	if _leaving:
		return
	_leaving = true
	_stop_audio()
	get_tree().paused = false
	get_tree().change_scene_to_file(path)

func blocks_jump_at(point: Vector2) -> bool:
	return status!="running" or _pause_hit(point) or CROUCH_HIT_RECT.has_point(point)

func _pause_hit(point: Vector2) -> bool:
	return is_instance_valid(_pause_button) and Rect2(408,0,72,43).has_point(point)

func _release_touch(index: int) -> void:
	var action: String=_touch_actions.get(index,"")
	_touch_actions.erase(index)
	var source:="touch_%d"%index
	if action=="duck": player.set_crouch(false,source)
	elif action=="jump": player.release_jump(source)

func _input(event: InputEvent) -> void:
	# One authoritative path BEFORE GUI: direct touch IDs don't depend on
	# emulated mouse or a Control consuming the release event. Modal
	# buttons retain ordinary GUI processing; gameplay pause is handled here.
	if not is_node_ready() or status!="running" or _leaving: return
	if event is InputEventScreenTouch:
		if event.canceled or not event.pressed:
			if _touch_actions.has(event.index):
				var action: String=_touch_actions[event.index]
				_release_touch(event.index)
				get_viewport().set_input_as_handled()
				if action=="pause" and not event.canceled and _pause_hit(event.position): _pause_run()
			return
		if _touch_actions.has(event.index): _release_touch(event.index)
		var source:="touch_%d"%event.index
		if _pause_hit(event.position):
			_touch_actions[event.index]="pause"
		elif CROUCH_HIT_RECT.has_point(event.position):
			_touch_actions[event.index]="duck"
			player.set_crouch(true,source)
		else:
			_touch_actions[event.index]="jump"
			player.press_jump(source)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.device==InputEvent.DEVICE_ID_EMULATION:
			get_viewport().set_input_as_handled()
			return
		if event.pressed:
			if not _mouse_action.is_empty():
				if _mouse_action=="duck": player.set_crouch(false,"mouse")
				else: player.release_jump("mouse")
			_mouse_action=""
			_mouse_action="pause" if _pause_hit(event.position) else ("duck" if CROUCH_HIT_RECT.has_point(event.position) else "jump")
			if _mouse_action=="duck": player.set_crouch(true,"mouse")
			elif _mouse_action=="jump": player.press_jump("mouse")
			get_viewport().set_input_as_handled()
		elif not _mouse_action.is_empty():
			var was_pause:=_mouse_action=="pause"
			if _mouse_action=="duck": player.set_crouch(false,"mouse")
			elif _mouse_action=="jump": player.release_jump("mouse")
			_mouse_action=""
			get_viewport().set_input_as_handled()
			if was_pause and _pause_hit(event.position): _pause_run()

func _go_back() -> void:
	match status:
		"running": _pause_run()
		"pause": _resume_run()
		"dialogue": _skip_dialogue()
		"failed", "result": _return_to_menu()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and status == "running":
		_pause_run()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_go_back()
			get_viewport().set_input_as_handled()
		elif status == "dialogue" and event.keycode in [KEY_SPACE, KEY_ENTER]:
			_next_dialogue()
			get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if is_instance_valid(MusicManager): MusicManager.reset_tempo()

func _stop_audio() -> void:
	pet.hush()
	for p in [voice, $CoinSfx, $HitSfx, player.get_node("JumpSfx")]:
		if is_instance_valid(p):
			p.stop()
			p.stream = null


func _quest_value() -> int:
	match GameData.QUESTS[_chapter].type:
		"stamps": return stamps
		"letters": return mail_collected
		"ducks": return safe_ducks
		"hits": return hit_count
	return 0

func _quest_success() -> bool:
	var q: Dictionary = GameData.QUESTS[_chapter]
	return _quest_value() <= int(q.goal) if q.type=="hits" else _quest_value()>=int(q.goal)

func _quest_status() -> String:
	var q: Dictionary = GameData.QUESTS[_chapter]
	var suffix := "%d/%d ош." % [hit_count,q.goal] if q.type=="hits" else "%d/%d" % [mini(_quest_value(),int(q.goal)),q.goal]
	return "%s · %s" % [q.name,suffix] + (" ✓" if _quest_success() else "")

func _dialogue_emotion(line: int) -> String:
	var emotion_rows := [
		["happy","approving","determined","surprised","happy","approving","determined"],
		["happy","surprised","determined","happy","happy","surprised","happy"],
		["worried","relieved","determined","relieved","worried","approving","relieved"],
		["worried","surprised","happy","happy","worried","determined","relieved"],
		["happy","relieved","determined","happy","happy","happy","approving"],
		["surprised","relieved","determined","happy","worried","determined","happy"],
		["worried","worried","happy","relieved","surprised","relieved","happy"],
		["happy","approving","relieved","happy","approving","surprised","approving"],
		["surprised","approving","determined","happy","surprised","approving","happy"],
		["happy","approving","determined","happy","happy","approving","happy"]
	]
	return emotion_rows[_chapter][clampi(line,0,6)]
