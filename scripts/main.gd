extends Node2D
const U := preload("res://scripts/core/ui_style.gd")
const Layout := preload("res://scripts/core/route_layout.gd")
const Marker := preload("res://scripts/core/delivery_marker.gd")
const OBSTACLE := preload("res://scenes/obstacle.tscn")
const ENVELOPE := preload("res://scenes/envelope.tscn")
const START_X := 80.0
const REQUIRED := 3
const SEGMENTS := Layout.SEGMENTS
const ENDLESS_REGIONS := [1,9,6,10,7,3,2,5,8,4]
const ENDLESS_NAMES := ["Город","Деревня","Горы","Море","Порт","Набережная","Парк","Рынок","Площадь","Вокзал"]
const ENDLESS_WEATHER := [0,1,4,2,3]
const ENDLESS_REGION_SECONDS := 38.0
const ENDLESS_WEATHER_SECONDS := 19.0
const ENDLESS_SPEED_MAX := 320.0

var score := 0
var best := 0
var speed := 160.0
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
var _route_length := 22600.0
var _entry_index := 0
var _pickup_sound_time := 0.0
var _crouch_button: Button
var _touch_duck_id := -1
var _entries: Array[Dictionary] = []
var _goals: Array[float] = []
var _goal_marks: Array[Node2D] = []
var _invulnerability := 0.0
var _next_batch := 0.0
var _endless_time := 0.0
var _endless_region := 0
var _endless_weather_step := 0
var _endless_next_region_time := ENDLESS_REGION_SECONDS
var _endless_next_weather_time := ENDLESS_WEATHER_SECONDS
var _endless_batch_index := 0
var _endless_next_mail_batch := 0
var _obs_deck: Array[int] = []
var _transition_age := -1.0
var _transition_overlay: ColorRect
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
	var level: Dictionary = GameData.LEVELS[_chapter]
	_route_length = float(level.length)
	speed = (175.0 if _endless else float(level.speed)) * GameData.speed_multiplier()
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
	if ResourceLoader.exists(scenery):
		var environment: GDScript = load(scenery)
		environment.apply_to(self, 1 if _endless else _chapter + 1, GameData.reduced_motion)
	weather.configure(-1 if _endless else _chapter, GameData.reduced_motion)
	_build_hud()
	if _endless:
		_transition_overlay = ColorRect.new()
		_transition_overlay.color = Color(0.17,0.25,0.31,0.0)
		_transition_overlay.size = Vector2(480,270)
		_transition_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$WeatherCanvas.add_child(_transition_overlay)
		_apply_endless_region()
		_endless_zone_banner = U.label(_hud,Rect2(102,91,276,33),"",15,U.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		_endless_zone_banner.add_theme_color_override("font_outline_color",Color("#182934"))
		_endless_zone_banner.add_theme_constant_override("outline_size",4)
		_endless_zone_banner.visible=false
		_announce_endless_region()
	_rng.seed = GameData.run_seed if GameData.run_seed != 0 else int(Time.get_ticks_usec())
	if _endless:
		_next_batch = START_X + 160
		_extend_endless(START_X + 1100)
	else:
		var track: Dictionary = Layout.campaign(_chapter, _route_length, _rng.seed)
		_entries.assign(track.entries)
		_goals.assign(track.goals)
		_spawn_campaign_from(START_X - 1)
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

func _process(delta: float) -> void:
	if status != "running" or _leaving:
		return
	camera.position.x = player.position.x + 160.0
	ground_body.position.x = player.position.x
	player.speed = speed
	_pickup_sound_time = maxf(0.0,_pickup_sound_time-delta)
	if is_instance_valid(_crouch_button):
		_crouch_button.text = "↓ Пригнулась" if player.crouching else "↓ Пригнуться"
	if _invulnerability > 0.0:
		_invulnerability = maxf(0.0, _invulnerability - delta)
		player.visual.modulate.a = 0.6 if GameData.reduced_motion else (0.42 if int(_invulnerability * 10.0) % 2 == 0 else 1.0)
	else:
		player.visual.modulate.a = 1.0

	for obs in get_tree().get_nodes_in_group("obstacles"):
		if obs.kind == Layout.OVERHEAD and player.crouching and absf(obs.position.x-player.position.x) <= 28:
			obs.ducked = true
		if not obs.scored and obs.position.x < player.position.x - 42.0:
			obs.scored = true
			score += 1
			if obs.kind == Layout.OVERHEAD and obs.ducked and not obs.hit_player:
				safe_ducks += 1
				_feedback("Отлично! Навес пройден безопасно",1.5)

		if obs.position.x < player.position.x - 300:
			obs.queue_free()
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if pickup.position.x < player.position.x - 300:
			pickup.queue_free()

	if _endless:
		_update_endless(delta)
		_extend_endless(player.position.x + 1050)
	else:
		_extend_campaign(player.position.x+1050.0)
		_check_gate()
	if _feedback_time <= 0 and not player.crouching:
		for obs in get_tree().get_nodes_in_group("obstacles"):
			if obs.kind == Layout.OVERHEAD and obs.position.x-player.position.x > 35 and obs.position.x-player.position.x < 210:
				_feedback("Навес впереди! Удерживайте «Пригнуться»",1.4)
				break
	if _feedback_time > 0:
		_feedback_time = maxf(0.0, _feedback_time - delta)
		_feedback_label.visible = _feedback_time > 0
	_update_hud()

func _build_hud() -> void:
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome.add_child(_hud)
	U.panel(_hud, Rect2(5, 4, 470, 48), Color(0.06, 0.13, 0.19, 0.94))
	_route_label = U.label(_hud, Rect2(11, 5, 188, 18), "", 12, U.GOLD)
	_score_label = U.label(_hud, Rect2(11, 23, 117, 18), "", 11)
	_bag_label = U.label(_hud, Rect2(130, 23, 91, 18), "", 11)
	_stamp_label = U.label(_hud, Rect2(222, 23, 65, 18), "", 11)
	_hearts_label = U.label(_hud, Rect2(200, 5, 99, 18), "", 12, Color("#ffd4d6"), HORIZONTAL_ALIGNMENT_CENTER)
	_crouch_button = U.button(_hud,Rect2(8,244,121,25),"↓ Пригнуться",func(): pass,false,11)
	_crouch_button.name = "CrouchButton"
	_crouch_button.button_down.connect(func(): player.set_crouch(true,"button"))
	_crouch_button.button_up.connect(func(): player.set_crouch(false,"button"))
	var weather_label: Label = $UI/WeatherLabel
	weather_label.reparent(_hud)
	weather_label.position = Vector2(301, 4)
	weather_label.size = Vector2(110, 17)
	_next_label = U.label(_hud, Rect2(289, 24, 123, 15), "", 10, U.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_pause_button = U.button(_hud, Rect2(417, 6, 55, 35), "Пауза", _pause_run, false, 11)
	_pause_button.name = "PauseButton"
	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0
	_progress_bar.max_value = 100
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_bar.add_theme_stylebox_override("background", U.box(Color("#345063"), Color("#577282"), 2, 0))
	_progress_bar.add_theme_stylebox_override("fill", U.box(U.GOLD, U.GOLD, 2, 0))
	_hud.add_child(_progress_bar)
	_progress_bar.position = Vector2(10, 45)
	_progress_bar.size = Vector2(460, 3)
	_progress_bar.visible = not _endless
	_feedback_label = U.label(_hud, Rect2(58, 59, 364, 31), "", 11, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_feedback_label.add_theme_color_override("font_outline_color", Color("#152c3b"))
	_feedback_label.add_theme_constant_override("outline_size", 4)
	_feedback_label.visible = false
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
		_next_label.text = "Темп ×%.1f" % (speed/(175.0*GameData.speed_multiplier()))
		_quest_label.text = "Зона %d · Рекорд: %d" % [_endless_region+1,maxi(score,best)]
	else:
		var distance := int(maxf(0.0, _goals[delivered] - player.position.x) / 8.0) if delivered < SEGMENTS else 0
		_next_label.text = "Адрес %d/%d · %d м" % [mini(SEGMENTS, delivered + 1), SEGMENTS, distance]
		_progress_bar.value = clampf((player.position.x - START_X) / _route_length * 100.0, 0, 100)
		_quest_label.text = _quest_status()

func _feedback(message: String, seconds: float = 2.0) -> void:
	_feedback_label.text = message
	_feedback_label.visible = true
	_feedback_time = seconds

func _spawn_entry(entry: Dictionary) -> void:
	if entry.kind == "hazard":
		var obs = OBSTACLE.instantiate()
		obs.kind = int(entry.obstacle)
		var y: float = [222.0, 230.0, 226.0, 227.0, 235.0, 228.0, 200.0][obs.kind]
		obs.position = Vector2(float(entry.x), y)
		objects.add_child(obs)
		obs.body_entered.connect(_on_obstacle_hit.bind(obs))
	else:
		var pickup = ENVELOPE.instantiate()
		pickup.kind = str(entry.kind)
		pickup.position = Vector2(float(entry.x), float(entry.y))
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
		mark.position = Vector2(_goals[i], 240)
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
			_obs_deck.assign([0,1,2,3,4,5,6])
			# Fisher-Yates uses the run RNG, not global random state.
			for i in range(_obs_deck.size()-1,0,-1):
				var j := _rng.randi_range(0,i)
				var tmp := _obs_deck[i]
				_obs_deck[i] = _obs_deck[j]
				_obs_deck[j] = tmp
		var kind: int = _obs_deck.pop_back()
		var span := lerpf(760.0,510.0,clampf((speed/GameData.speed_multiplier()-175.0)/(ENDLESS_SPEED_MAX-175.0),0.0,1.0))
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

func _update_endless(delta: float) -> void:
	_endless_time += delta
	# Smoothly increase speed even if the player misses obstacles. Cap retains
	# a physically possible jump interval and sufficient mobile reaction time.
	speed = minf(ENDLESS_SPEED_MAX,175.0+_endless_time*1.05)*GameData.speed_multiplier()
	if _endless_time >= _endless_next_region_time:
		_endless_next_region_time += ENDLESS_REGION_SECONDS
		_transition_age = 0.0
		if GameData.reduced_motion:
			_endless_region += 1
			_on_enter_endless_region()
			_apply_endless_region()
			_announce_endless_region()
			_transition_age = -1.0
	if _transition_age >= 0.0:
		var prior := _transition_age
		_transition_age += delta
		if prior < 0.42 and _transition_age >= 0.42:
			_endless_region += 1
			_on_enter_endless_region()
			_apply_endless_region()
			_announce_endless_region()
		var fade := smoothstep(0.0,0.42,_transition_age) if _transition_age < 0.42 else 1.0-smoothstep(0.42,0.9,_transition_age)
		_transition_overlay.color.a = 0.82*fade
		if _transition_age >= 0.9:
			_transition_overlay.color.a = 0.0
			_transition_age = -1.0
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
	if _endless_region%3==0:
		hearts = mini(GameData.max_health(),hearts+1)

func _apply_endless_region() -> void:
	var district: int = ENDLESS_REGIONS[_endless_region % ENDLESS_REGIONS.size()]
	var scenery := "res://scripts/chapter_environment.gd"
	if ResourceLoader.exists(scenery):
		var environment: GDScript = load(scenery)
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
	if body == player and obstacle != null: obstacle.hit_player = true
	if status != "running" or body != player or _invulnerability > 0:
		return
	hearts -= 1
	hit_count += 1
	_invulnerability = 1.75
	$HitSfx.play()
	if player.visual.has_method("show_emotion"): player.visual.show_emotion("hurt")
	if hearts <= 0:
		_fail(false)
	else:
		_feedback("Осторожнее! Осталось сердец: %d" % hearts)
	_update_hud()

func _check_gate() -> void:
	if delivered >= SEGMENTS or player.position.x < _goals[delivered]:
		return
	if bag < REQUIRED:
		_fail(true)
		return
	bag -= REQUIRED
	delivered += 1
	score += 25
	_goal_marks[delivered - 1].set_completed(true)
	hearts = mini(GameData.max_health(), hearts + 1)
	$CoinSfx.volume_db = -2.0
	$CoinSfx.play()
	if player.visual.has_method("show_emotion"): player.visual.show_emotion("celebrate")
	_update_hud()
	_feedback("Письма доставлены! +25 · контрольная точка", 3)
	if delivered == SEGMENTS:
		_complete()
		return
	_make_checkpoint(_goals[delivered - 1] + 40.0)
	GameData.store_checkpoint(_checkpoint)
	var conversations := [
		[[4],[5,6],[]],
		[[4,5],[1,2],[6]],
		[[4,5,6],[1,2],[]],
		[[4],[5],[1,6]],
		[[1,2],[4,5],[6]],
		[[4,5],[1,2],[6]],
		[[4,5],[1,2],[6]],
		[[4,5],[1,2],[6]]
	]
	var indices: Array[int] = []
	indices.assign(conversations[_chapter][delivered-1])
	if not indices.is_empty(): _show_dialogue(indices,_resume_run)

func _make_checkpoint(x: float) -> void:
	_checkpoint = {"x":x, "score":score, "bag":bag, "stamps":stamps, "delivered":delivered, "hearts":hearts, "hits":hit_count,"letters":mail_collected,"ducks":safe_ducks}

func _restore_checkpoint() -> void:
	if _endless:
		_restart()
		return
	_close_modal()
	score = int(_checkpoint.score)
	bag = int(_checkpoint.bag)
	stamps = int(_checkpoint.stamps)
	delivered = int(_checkpoint.delivered)
	hit_count = int(_checkpoint.hits)
	mail_collected = int(_checkpoint.get("letters",delivered*REQUIRED))
	safe_ducks = int(_checkpoint.get("ducks",0))
	hearts = mini(GameData.max_health(), maxi(2, int(_checkpoint.hearts)))
	player.dead = false
	player.position = Vector2(float(_checkpoint.x), 222)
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
	player.reset_input()
	_touch_duck_id = -1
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
	U.label(m, Rect2(74, 99, 332, 22), "%s · %d очков" % [medal_word, score], 15, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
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
	U.panel(m, Rect2(56, 72, 368, 156))
	var title := "Не хватило писем" if missing_letters else "Маршрут завершён"
	U.label(m, Rect2(67, 80, 346, 25), title, 17, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var description := "Нужно %d письма, собрано: %d.\nПопробуйте этот участок снова." % [REQUIRED, bag] if missing_letters else "Очки: %d  ·  Марки: %d\n%s" % [score, stamps, "Рекорд: %d · Зон: %d" % [GameData.endless_best,_endless_region+1] if _endless else "Продолжите с контрольной точки."]
	U.label(m, Rect2(72, 109, 336, 45), description, 12, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	U.button(m, Rect2(72, 158, 336, 31), "Повторить" if _endless or delivered == 0 else "С контрольной точки", _restore_checkpoint, true, 12)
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
	return status != "running" or (is_instance_valid(_pause_button) and _pause_button.get_global_rect().has_point(point)) or (is_instance_valid(_crouch_button) and _crouch_button.get_global_rect().has_point(point))

func _input(event: InputEvent) -> void:
	# ScreenTouch is handled directly to support the held button even with
	# multi-touch / Android's synthetic mouse events.
	if not is_instance_valid(_crouch_button) or status != "running": return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_duck_id == -1 and _crouch_button.get_global_rect().has_point(event.position):
			_touch_duck_id = event.index
			player.set_crouch(true,"touch")
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch_duck_id:
			_touch_duck_id = -1
			player.set_crouch(false,"touch")
			player.set_crouch(false,"button")
			get_viewport().set_input_as_handled()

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
	elif what == NOTIFICATION_APPLICATION_PAUSED and status == "running":
		_pause_run()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_go_back()
			get_viewport().set_input_as_handled()
		elif status == "dialogue" and event.keycode in [KEY_SPACE, KEY_ENTER]:
			_next_dialogue()
			get_viewport().set_input_as_handled()

func _stop_audio() -> void:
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
		["happy","approving","relieved","happy","approving","surprised","approving"]
	]
	return emotion_rows[_chapter][clampi(line,0,6)]
