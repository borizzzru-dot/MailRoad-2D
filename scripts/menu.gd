extends Node2D
const Pet := preload("res://scripts/pet.gd")
const Wardrobe := preload("res://scripts/core/wardrobe.gd")
var _home_pet: Pet
const Gesture := preload("res://scripts/menu_gesture.gd")
var _gesture: Gesture
const U := preload("res://scripts/core/ui_style.gd")
const SAKURA_PREVIEW := preload("res://scripts/sakura_visual.gd")
## Tap points are authored in the neutral 256px sprite's atlas coordinates.
## Only innocent, recognizable regions are interactive. Small margins make
## these targets easier to touch on phones without swallowing menu buttons.
const ReactionLines := preload("res://scripts/core/voice_reactions.gd")
const REACTIONS := ReactionLines.MENU
var _reactions := ReactionLines.new()
var _reaction_variant := ""
const REACTION_ZONES := [
	["hat", Rect2(99,37,67,34)],
	["hair", Rect2(82,66,36,50)],
	["face", Rect2(118,69,43,31)],
	["uniform", Rect2(104,99,51,40)],
	["bag", Rect2(82,138,28,34)],
	["hands", Rect2(108,141,21,32)],
	["hands", Rect2(150,140,16,32)],
	["shoes", Rect2(106,174,54,69)],
]
const REACTION_IDLE_TIME := 2.4
signal screen_changed(screen: String)
var current_screen := ""
var _leaving := false
var _setting_controls: Control
var _map_page := 0
var _reaction_remaining := 0.0
var _reaction_id := ""
var _reaction_caption: Label
var _reaction_card: Panel
var _reaction_marker: Label
var _reaction_count := 0
@onready var menu_voice: AudioStreamPlayer = $MenuSpeech
@onready var chrome: Control = $Chrome
@onready var avatar: Sprite2D = $SakuraPreview

func _ready() -> void:
	get_tree().paused = false
	_gesture=Gesture.new()
	avatar.add_child(_gesture)
	_gesture.setup(avatar)
	menu_voice.bus = &"Реплики"
	menu_voice.add_to_group("music_duck_voice")
	_show_home()

func _clear(screen: String, show_avatar: bool = false) -> void:
	_stop_reaction()
	if is_instance_valid(_home_pet):
		_home_pet.hush()
		_home_pet = null
	_reaction_caption = null
	_reaction_card = null
	_reaction_marker = null
	for child in chrome.get_children():
		chrome.remove_child(child)
		child.queue_free()
	current_screen = screen
	avatar.visible = show_avatar
	avatar.set_process(show_avatar and not GameData.reduced_motion)
	screen_changed.emit(screen)

func _show_home() -> void:
	_clear("home", true)
	avatar.apply_skin(GameData.skin_id)
	_home_pet = Pet.new()
	_home_pet.name = "HomePet"
	chrome.add_child(_home_pet)
	_home_pet.position = Vector2(52,237)
	_home_pet.configure(GameData.pet_id, "menu")
	U.panel(chrome, Rect2(13, 13, 185, 55), Color(0.06, 0.14, 0.21, 0.90))
	U.label(chrome, Rect2(23, 16, 165, 26), "ДОРОГА ПИСЕМ", 18, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(chrome, Rect2(18, 43, 175, 17), "История Сакуры", 11, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_reaction_card = U.panel(chrome, Rect2(13,73,185,43), Color(0.06,0.14,0.21,0.92))
	_reaction_card.name = "SakuraSpeechCard"
	_reaction_card.visible = false
	U.label(_reaction_card, Rect2(5,2,175,11), "САКУРА", 9, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_reaction_caption = U.label(_reaction_card, Rect2(6,13,173,28), "", 10, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_reaction_caption.name = "SakuraCaption"
	_reaction_marker = U.label(chrome, Rect2(139,135,18,19), "✦", 15, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_reaction_marker.visible = false
	U.panel(chrome, Rect2(40, 240, 127, 22), Color(0.06, 0.14, 0.21, 0.90))
	U.label(chrome, Rect2(44, 242, 119, 16), "%s · ур. %d" % [GameData.rank_name(),GameData.rank()], 9, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	U.panel(chrome, Rect2(204, 13, 264, 249))
	U.label(chrome, Rect2(216, 22, 240, 19), "Куда отправимся сегодня?", 13, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.button(chrome, Rect2(218, 47, 236, 35), "Карта города  ·  %d / %d" % [GameData.completed_routes(),GameData.LEVELS.size()], _show_routes, true, 15).name = "StoryButton"
	U.button(chrome, Rect2(218, 87, 236, 35), "Безлимитный мир", _start_endless, false, 13).name = "EndlessButton"
	U.label(chrome, Rect2(220, 122, 232, 18), "10 местностей · рекорд %d" % GameData.endless_best, 10, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	U.button(chrome, Rect2(218, 143, 116, 33), "Как играть", _show_help, false, 12)
	U.button(chrome, Rect2(338, 143, 116, 33), "Настройки", _show_settings, false, 12).name = "SettingsButton"
	U.button(chrome, Rect2(218,182,236,34), "Магазин скинов и питомцев", _show_shop, false, 13).name = "ShopButton"
	U.button(chrome, Rect2(378,221,76,31), "Выход", _show_exit, false, 11).name = "ExitButton"
	U.label(chrome, Rect2(218,219,155,17), "Опыт: %d · Доставок: %d" % [GameData.xp,GameData.total_deliveries], 9, U.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	U.label(chrome, Rect2(218,236,155,16), "v%s · %s" % [ProjectSettings.get_setting("application/config/version"),Wardrobe.coins_text(GameData.coins)], 9, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)

# A miniature sunset postcard behind the fitting preview. Static pixel bands
# and silhouettes are drawn once, with no viewport, timer or extra textures.
class ShopPostcard extends Node2D:
	func _draw() -> void:
		for i in 22:
			draw_rect(Rect2(2,6+i*6,167,6), Color("#35546a").lerp(Color("#f6b994"), i/21.0))
		draw_circle(Vector2(39,54),19,Color("#ffe3aa"))
		for p in [Vector2(14,48),Vector2(37,64),Vector2(128,34)]:
			draw_rect(Rect2(p.x,p.y,31,2),Color("#ffe8cc"))
			draw_rect(Rect2(p.x+7,p.y-2,15,2),Color("#ffe8cc"))
		draw_colored_polygon(PackedVector2Array([Vector2(2,106),Vector2(54,72),Vector2(133,114),Vector2(169,80),Vector2(169,140),Vector2(2,140)]), Color("#65678a"))
		for i in 15:
			var h := 15 + (i*29)%23
			draw_rect(Rect2(3+i*11,140-h,11,h),Color("#354460"))
			for j in 3:
				if (i+j)%3:
					draw_rect(Rect2(6+i*11,144-h+j*4,4,2),Color("#efc088"))
		draw_rect(Rect2(2,139,167,3),Color("#ffe7c0"))
		draw_rect(Rect2(2,142,167,10),Color("#ad7f79"))

func _show_shop(tab: String = "skin", preview: String = "", failed: bool = false) -> void:
	_clear("shop")
	var skins := tab == "skin"
	var equipped: String = GameData.skin_id if skins else GameData.pet_id
	var selected := preview if not preview.is_empty() else equipped
	var item: Dictionary = Wardrobe.ITEMS[selected]
	U.panel(chrome, Rect2(12,10,456,250))
	U.button(chrome, Rect2(23,18,68,30), "Назад", _show_home, false, 11)
	U.label(chrome, Rect2(102,17,220,31), "Магазин", 17, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(chrome, Rect2(324,19,128,28), Wardrobe.coins_text(GameData.coins), 12, U.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var display := U.panel(chrome, Rect2(23,55,171,158), Color("#35546a"))
	display.add_child(ShopPostcard.new())
	var model := SAKURA_PREVIEW.new()
	model.name = "Fitting"
	model.idle_preview = not GameData.reduced_motion
	model.sprite_scale = 0.70 if skins else 0.56
	model.position = Vector2(105 if skins else 119,148)
	display.add_child(model)
	model.apply_skin(selected if skins else GameData.skin_id)
	var dog := Pet.new()
	dog.name = "PetPreview"
	display.add_child(dog)
	dog.position = Vector2(45 if skins else 51,149)
	dog.scale = Vector2.ONE * (1.0 if skins else 1.55)
	dog.configure(GameData.pet_id if skins else selected, "shop")
	dog.set_process(not GameData.reduced_motion)
	U.label(chrome, Rect2(20,218,177,16), "Маршрут: +12 монет", 10, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(chrome, Rect2(20,234,177,16), "Безлимит: 1 за 10 очков", 10, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	U.button(chrome, Rect2(203,55,123,28), "Скины", _show_shop.bind("skin"), skins, 12).name = "SkinsTab"
	U.button(chrome, Rect2(331,55,125,28), "Питомцы", _show_shop.bind("pet"), not skins, 12).name = "PetsTab"
	var options := Wardrobe.SKINS if skins else Wardrobe.PETS
	var step := 32 if skins else 43
	for i in options.size():
		var id: String = options[i]
		var row: Dictionary = Wardrobe.ITEMS[id]
		var focus := selected == id
		var h := step - 4
		var button := U.button(chrome, Rect2(203,88+step*i,253,h), "", _show_shop.bind(tab,id), focus)
		button.name = "Item_" + id
		button.accessibility_name = row.title
		if skins:
			for j in 3:
				var swatch := ColorRect.new()
				swatch.color = Color(row[["shade","mid","light"][j]])
				swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
				swatch.position = Vector2(9+j*8,7)
				swatch.size = Vector2(8,14)
				button.add_child(swatch)
		else:
			var icon := Pet.new()
			button.add_child(icon)
			icon.configure(id,"shop")
			icon.position = Vector2(23,32)
			icon.scale = Vector2.ONE * 0.60
			icon.set_process(false)
		var status := "Выбрано" if id == equipped else ("Куплено" if id in GameData.owned else Wardrobe.coins_text(row.cost))
		U.label(button, Rect2(42,0,134,h), row.title, 11, U.DARK if focus else U.TEXT)
		U.label(button, Rect2(177,0,68,h), status, 10, U.DARK if focus else U.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	var action := "Выбрать"
	var disabled := false
	if failed:
		action = "Сбой записи · повторить"
	elif selected == equipped:
		action = "Уже выбрано"
		disabled = true
	elif selected not in GameData.owned:
		disabled = GameData.coins < item.cost
		action = "Нужно ещё: " + Wardrobe.coins_text(item.cost - GameData.coins) if disabled else "Купить и выбрать · " + Wardrobe.coins_text(item.cost)
	var confirm := U.button(chrome, Rect2(203,219,253,32), action, _choose_item.bind(tab,selected), true, 12)
	confirm.name = "ShopAction"
	confirm.disabled = disabled

func _choose_item(tab: String, id: String) -> void:
	_show_shop(tab, id, not GameData.buy_or_equip(id))

func _zone_at(point: Vector2) -> String:
	# No camera is present in this scene. Inverse canvas transform accounts
	# for root viewport stretching and the sprite's exact foot/pixel pivot.
	var atlas_point: Vector2 = avatar.get_global_transform_with_canvas().affine_inverse() * point + SAKURA_PREVIEW.PIVOT
	for item in REACTION_ZONES:
		if item[1].has_point(atlas_point):
			return item[0]
	return ""

func _stop_reaction() -> void:
	if is_instance_valid(_gesture): _gesture.stop()
	if is_instance_valid(menu_voice):
		menu_voice.stop()
		menu_voice.stream = null
	_reaction_id = ""
	_reaction_variant = ""
	_reaction_remaining = 0.0
	# Reset the panel before navigation or after the current line is done.
	if is_instance_valid(_reaction_caption):
		_reaction_caption.text = ""
	if is_instance_valid(_reaction_card):
		_reaction_card.visible = false
		_reaction_card.add_theme_stylebox_override("panel", U.box(Color(0.06,0.14,0.21,0.92), Color("#527383"), 8, 1))
	if is_instance_valid(_reaction_marker):
		_reaction_marker.visible = false

func _react_to_tap(zone: String, point: Vector2) -> void:
	# A completed voice/caption is always allowed to finish. Fast repeated
	# taps and synthesized mouse events cannot overlap or restart a line.
	if current_screen != "home" or _leaving or _reaction_remaining > 0.0 or not REACTIONS.has(zone):
		return
	var reaction: Dictionary = _reactions.next_line(zone, REACTIONS[zone])
	_reaction_id = zone
	_reaction_variant = reaction.id
	_reaction_count += 1
	_reaction_remaining = REACTION_IDLE_TIME
	var clip: AudioStream = ReactionLines.clip_for(reaction)
	var voice_enabled := clip != null and GameData.voice_volume > 0.0
	if clip != null:
		_reaction_remaining = maxf(REACTION_IDLE_TIME,clip.get_length()+0.35)
	if voice_enabled:
		menu_voice.stream = clip
		menu_voice.play()
	# Keep the conversation legible if the voice is muted or unavailable.
	_reaction_caption.text = reaction.line if GameData.subtitles or not voice_enabled else ""
	_reaction_card.visible = not _reaction_caption.text.is_empty()
	_reaction_card.add_theme_stylebox_override("panel", U.box(Color(0.08,0.16,0.22,0.98), U.GOLD, 8, 1))
	if not GameData.reduced_motion:
		_gesture.begin(zone, reaction.id)
		_reaction_marker.position.y = clampf(point.y-9.0,118.0,216.0)
		_reaction_marker.visible = true

func _process(delta: float) -> void:
	if is_instance_valid(_gesture) and _gesture.visible: _gesture.step(delta)
	if _reaction_remaining > 0.0:
		_reaction_remaining = maxf(0.0, _reaction_remaining-delta)
		if _reaction_remaining <= 0.0:
			_stop_reaction()

func _input(event: InputEvent) -> void:
	if current_screen != "home" or _leaving:
		return
	var point := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		point = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		point = event.position
	else:
		return
	if is_instance_valid(_home_pet) and _home_pet.tap(point):
		_stop_reaction()
		get_viewport().set_input_as_handled()
		return
	var zone := _zone_at(point)
	if not zone.is_empty():
		_home_pet.hush()
		_react_to_tap(zone,point)
		get_viewport().set_input_as_handled()

func _header(title: String, subtitle: String, back: Callable) -> void:
	U.panel(chrome, Rect2(12, 10, 456, 250))
	U.button(chrome, Rect2(23, 20, 68, 30), "Назад", back, false, 11)
	U.label(chrome, Rect2(96, 17, 355, 21), title, 17, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(chrome, Rect2(96, 39, 355, 15), subtitle, 10, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

func _show_routes() -> void:
	_clear("routes")
	_header("Карта города", "%s · %d/%d маршрутов · %d опыта" % [GameData.rank_name(),GameData.completed_routes(),GameData.LEVELS.size(),GameData.xp], _show_home)
	U.button(chrome,Rect2(381,17,68,22),"Схема",_show_city_scheme,false,10)
	for j in 4:
		var i := _map_page*4+j
		if i >= GameData.LEVELS.size():
			break
		var d: Dictionary = GameData.LEVELS[i]
		var x := 23 + (j % 2) * 220
		var y := 57 + floori(j / 2.0) * 84
		var card := U.panel(chrome, Rect2(x, y, 214, 80), Color("#284d5d"))
		var is_locked := i > GameData.unlocked
		U.label(card, Rect2(7, 1, 200, 17), "%d. %s" % [i + 1,d.name], 12, U.GOLD)
		U.label(card, Rect2(7, 18, 200, 14), "%s · %s" % [d.district,d.weather],9,U.MUTED)
		U.label(card, Rect2(7,32,200,13), "%s  •  %d оч.  •  2 мин" % [_medal_text(GameData.medals[i])+(" +★" if GameData.quest_medals[i] else ""),GameData.records[i]],9,U.TEXT)
		var b := U.button(card,Rect2(7,49,200,27),"Закрыто" if is_locked else ("Продолжить" if GameData.can_resume(i) else "В путь"),_start_route.bind(i),not is_locked,11)
		b.disabled = is_locked
		b.name = "Route%d" % (i+1)
	if _map_page==2:
		for j in 2:
			var preview := U.panel(chrome,Rect2(23+j*220,142,214,82),Color("#284d5d"))
			var picture := TextureRect.new()
			picture.texture=load("res://assets/districts/c%d/card.png"%GameData.scenery_id(8+j))
			picture.position=Vector2(7,1)
			picture.size=Vector2(200,80)
			picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
			preview.add_child(picture)
	U.button(chrome,Rect2(23,229,140,25),"Старый город · 1–4", _select_map_page.bind(0),_map_page==0,10)
	U.button(chrome,Rect2(171,229,139,25),"Новые районы · 5–8", _select_map_page.bind(1),_map_page==1,10)
	U.button(chrome,Rect2(318,229,139,25),"Россия · 9–10", _select_map_page.bind(2),_map_page==2,10)

func _show_city_scheme() -> void:
	_clear("city")
	_header("Маршруты Сакуры","Десять маршрутов. Выберите доступный адрес.",_show_routes)
	var map := U.panel(chrome,Rect2(23,60,434,190),Color("#203f49"))
	# A connected serpentine schematic. Each district is a clickable node;
	# river and park provide landmarks, gold road links the full city.
	var river := ColorRect.new()
	river.color = Color("#335e7b")
	river.position = Vector2(0,86)
	river.size = Vector2(434,20)
	river.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(river)
	var road := Line2D.new()
	road.default_color = Color("#cda965")
	road.width = 5
	road.antialiased = true
	road.points = PackedVector2Array([Vector2(45,50),Vector2(132,50),Vector2(219,50),Vector2(306,50),Vector2(393,50),Vector2(427,50),Vector2(427,141),Vector2(393,141),Vector2(306,141),Vector2(219,141),Vector2(132,141),Vector2(45,141)])
	map.add_child(road)
	var labels := ["Почта","Парк","Набережная","Вокзал","Рынок","Пригород","Порт","Площадь","Москва","Йошкар-Ола"]
	for i in GameData.LEVELS.size():
		var col := i if i<5 else 9-i
		var x := 5+87*col
		var y := 13 if i<5 else 103
		var unlocked := i <= GameData.unlocked
		var done := GameData.medals[i]>0
		var card := U.button(map,Rect2(x,y,80,56),"%d  %s" %[i+1,"✓" if done else ("→" if unlocked else "×")],_start_route.bind(i),unlocked,14)
		card.disabled = not unlocked
		card.name = "CityNode%d" % (i+1)
		U.label(map,Rect2(x,y+57,80,18),labels[i],10,U.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	U.label(map,Rect2(5,83,95,19),"Река",9,U.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	U.label(map,Rect2(98,83,237,19),"Золото — маршрут · ✓ — пройдено",9,U.TEXT,HORIZONTAL_ALIGNMENT_CENTER)

func _select_map_page(page: int) -> void:
	_map_page = clampi(page,0,ceili(GameData.LEVELS.size()/4.0)-1)
	_show_routes()

func _medal_text(medal: int) -> String:
	return ["—", "бронза", "серебро", "золото"][clampi(medal, 0, 3)]

func _show_help() -> void:
	_clear("help")
	_header("Как играть", "Сюжетные маршруты и безлимитный мир со сменой погоды.", _show_home)
	U.panel(chrome, Rect2(24, 70, 431, 175), Color("#284d5d"))
	U.label(chrome, Rect2(36, 73, 407, 40), "Прыжок: коснитесь экрана или нажмите Пробел / ↑. Перепрыгивайте скейты. На луже можно поскользнуться!", 12)
	U.label(chrome, Rect2(36, 116, 407, 37), "Собирайте конверты. У золотого почтового ящика письма отправятся адресату автоматически.", 12)
	U.label(chrome, Rect2(36, 155, 407, 34), "Пригнитесь (↓ / S) под шлагбаумом или при атаке ястреба. Следите за его тенью на дороге.", 12)
	U.label(chrome, Rect2(36, 192, 407, 42), "Сюжет: 2 мин бега без пауз на диалоги. Сердца (4/3/2) не восполняются. В безлимите меняются районы, погода и скорость.", 11, U.MUTED)

func _show_settings() -> void:
	_clear("settings")
	_header("Настройки", "Все изменения сохраняются на устройстве", _show_home)
	U.button(chrome,Rect2(365,17,84,22),"Озвучка",_show_licenses,false,10)
	_setting_controls = Control.new()
	_setting_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome.add_child(_setting_controls)
	_setting_controls.position = Vector2(24, 58)
	_setting_controls.size = Vector2(432, 180)
	U.label(_setting_controls, Rect2(3, 1, 156, 24), "Сложность", 12)
	for i in 3:
		U.button(_setting_controls, Rect2(161 + i * 89, 1, 85, 24), ["Лёгкая", "Обычная", "Сложная"][i], _set_difficulty.bind(i), i == GameData.difficulty, 10)
	_slider(_setting_controls, "Звук игры", 27, GameData.effects_volume, _set_effects)
	_slider(_setting_controls, "Реплики", 53, GameData.voice_volume, _set_voice)
	_slider(_setting_controls, "Музыка", 79, MusicManager.volume, MusicManager.set_volume).name = "MusicVolume"
	U.button(_setting_controls, Rect2(3, 107, 209, 27), "Меньше движения: %s" % ("да" if GameData.reduced_motion else "нет"), _toggle_motion, GameData.reduced_motion, 10)
	U.button(_setting_controls, Rect2(219, 107, 209, 27), "Субтитры: %s" % ("да" if GameData.subtitles else "нет"), _toggle_subtitles, GameData.subtitles, 10)
	U.button(_setting_controls, Rect2(3, 145, 425, 35), "Обновить игру", _show_update, true, 13).name = "UpdateButton"
	U.label(chrome, Rect2(24,241,432,15), "Разработчики: Al29BUYO, Gezzavi", 10, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER).name = "DeveloperCredits"

func _slider(parent: Node, title: String, y: int, value: float, changed: Callable) -> HSlider:
	U.label(parent, Rect2(3, y, 155, 23), title, 12)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 1
	s.step = 0.05
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	parent.add_child(s)
	s.position = Vector2(163, y + 1)
	s.size = Vector2(262, 22)
	s.value_changed.connect(changed)
	return s

func _set_difficulty(index: int) -> void:
	GameData.difficulty = index
	GameData.save_progress()
	_show_settings()

func _set_effects(value: float) -> void:
	GameData.effects_volume = value
	GameData.apply_audio()
	GameData.save_progress()

func _set_voice(value: float) -> void:
	GameData.voice_volume = value
	GameData.apply_audio()
	GameData.save_progress()

func _toggle_motion() -> void:
	GameData.reduced_motion = not GameData.reduced_motion
	GameData.save_progress()
	_show_settings()

func _toggle_subtitles() -> void:
	GameData.subtitles = not GameData.subtitles
	GameData.save_progress()
	_show_settings()

func _show_licenses() -> void:
	_clear("licenses")
	_header("Озвучка и лицензии","Русские реплики и сведения об использованных голосах",_show_settings)
	var scroll := ScrollContainer.new()
	chrome.add_child(scroll)
	scroll.position = Vector2(25,60)
	scroll.size = Vector2(430,189)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var info := RichTextLabel.new()
	info.custom_minimum_size = Vector2(413,0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.fit_content = true
	info.scroll_active = false
	info.add_theme_font_size_override("normal_font_size",11)
	info.add_theme_color_override("default_color",U.TEXT)
	scroll.add_child(info)
	var content := "Диалоги игры на русском языке. Голоса синтезированы; в приложении хранятся записи и сведения об источниках.

"
	var docs: Array[String] = ["README.md","NOTICE.txt","LICENSE-DIALOGS-OPENRAIL.txt","LICENSE-TERATTS.txt","LICENSE-TERATTS-OPENRAIL.txt"]
	for filename in DirAccess.get_files_at("res://assets/voices"):
		if filename.to_upper().begins_with("LICENSE") and filename.get_extension().to_lower() in ["txt","md"] and filename not in docs:
			docs.append(filename)
	for filename in docs:
		var path: String = "res://assets/voices/"+filename
		if FileAccess.file_exists(path):
			content += filename + "
" + FileAccess.get_file_as_string(path) + "

"
	info.text = content

func _show_update() -> void:
	_clear("update")
	_header("Обновление игры", "Проверка версии и установка", _show_settings)
	var path := "res://addons/mailroad_updater/update_panel.tscn"
	if ResourceLoader.exists(path):
		var scene: PackedScene = load(path)
		var scroll := ScrollContainer.new()
		chrome.add_child(scroll)
		scroll.position = Vector2(25, 62)
		scroll.size = Vector2(430, 185)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var control: Control = scene.instantiate()
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		control.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(control)
	else:
		U.label(chrome, Rect2(37, 82, 406, 80), "Модуль обновления недоступен в этой сборке. Используйте страницу официального выпуска.", 14, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

func _show_exit() -> void:
	_clear("exit")
	U.panel(chrome, Rect2(80, 77, 320, 120))
	U.label(chrome, Rect2(95, 88, 290, 46), "Завершить работу игры?\nВаши рекорды сохранены.", 14, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	U.button(chrome, Rect2(96, 143, 137, 35), "Остаться", _show_home)
	U.button(chrome, Rect2(246, 143, 137, 35), "Выйти", _exit_game, true)

func _start_route(index: int) -> void:
	if index > GameData.unlocked:
		return
	GameData.configure_run("story", index, false, GameData.can_resume(index))
	_start_game()

func _start_endless() -> void:
	GameData.configure_run("endless")
	_start_game()

func _start_game() -> void:
	if _leaving: return
	_leaving = true
	_stop_reaction()
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _exit_game() -> void:
	if not _leaving:
		_leaving = true
		_stop_reaction()
		GameData.save_progress()
		MusicManager.stop_for_exit()
		# Give the real audio mixer time to release the Ogg decoder.
		await get_tree().create_timer(0.35).timeout
		get_tree().quit()

func _go_back() -> void:
	match current_screen:
		"home": _show_exit()
		"update", "licenses": _show_settings()
		"city": _show_routes()
		_: _show_home()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		if is_instance_valid(_home_pet): _home_pet.hush()
		_stop_reaction()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_go_back()
			get_viewport().set_input_as_handled()
		elif current_screen == "home" and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_show_routes()
			get_viewport().set_input_as_handled()
