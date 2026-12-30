extends Node2D
const U := preload("res://scripts/core/ui_style.gd")
signal screen_changed(screen: String)
var current_screen := ""
var _leaving := false
var _setting_controls: Control
@onready var chrome: Control = $Chrome
@onready var avatar: Sprite2D = $SakuraPreview

func _ready() -> void:
	get_tree().paused = false
	_show_home()

func _clear(screen: String, show_avatar: bool = false) -> void:
	for child in chrome.get_children():
		chrome.remove_child(child)
		child.queue_free()
	current_screen = screen
	avatar.visible = show_avatar
	avatar.set_process(show_avatar and not GameData.reduced_motion)
	screen_changed.emit(screen)

func _show_home() -> void:
	_clear("home", true)
	U.panel(chrome, Rect2(13, 13, 185, 55), Color(0.06, 0.14, 0.21, 0.90))
	U.label(chrome, Rect2(23, 16, 165, 26), "ДОРОГА ПИСЕМ", 18, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(chrome, Rect2(18, 43, 175, 17), "История Сакуры", 11, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	U.panel(chrome, Rect2(40, 240, 127, 22), Color(0.06, 0.14, 0.21, 0.90))
	U.label(chrome, Rect2(44, 242, 119, 16), "Сакура · почтальон", 10, U.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	U.panel(chrome, Rect2(204, 13, 264, 249))
	U.label(chrome, Rect2(216, 22, 240, 19), "Куда отправимся сегодня?", 13, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.button(chrome, Rect2(218, 47, 236, 35), "История  ·  %d / 4" % GameData.medals.filter(func(x): return x > 0).size(), _show_routes, true, 15).name = "StoryButton"
	U.button(chrome, Rect2(218, 87, 236, 35), "Бесконечный маршрут", _start_endless, false, 13).name = "EndlessButton"
	U.label(chrome, Rect2(220, 122, 232, 18), "Рекорд: %d очков" % GameData.endless_best, 10, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	U.button(chrome, Rect2(218, 143, 116, 33), "Как играть", _show_help, false, 12)
	U.button(chrome, Rect2(338, 143, 116, 33), "Настройки", _show_settings, false, 12).name = "SettingsButton"
	U.button(chrome, Rect2(218, 182, 236, 34), "Выход", _show_exit, false, 12).name = "ExitButton"
	U.label(chrome, Rect2(224, 225, 224, 22), "Версия %s" % ProjectSettings.get_setting("application/config/version"), 10, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

func _header(title: String, subtitle: String, back: Callable) -> void:
	U.panel(chrome, Rect2(12, 10, 456, 250))
	U.button(chrome, Rect2(23, 20, 68, 30), "Назад", back, false, 11)
	U.label(chrome, Rect2(96, 17, 355, 21), title, 17, U.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	U.label(chrome, Rect2(96, 39, 355, 15), subtitle, 10, U.MUTED, HORIZONTAL_ALIGNMENT_CENTER)

func _show_routes() -> void:
	_clear("routes")
	_header("История города", "Четыре маршрута · соберите письма и доставьте по трём адресам", _show_home)
	for i in 4:
		var d: Dictionary = GameData.LEVELS[i]
		var x := 23 + (i % 2) * 220
		var y := 61 + (i / 2) * 93
		var card := U.panel(chrome, Rect2(x, y, 214, 88), Color("#284d5d"))
		var is_locked := i > GameData.unlocked
		U.label(card, Rect2(7, 3, 200, 18), "%d. %s" % [i + 1, d.name], 12, U.GOLD)
		U.label(card, Rect2(7, 22, 200, 14), "%s · %s" % [d.district, d.weather], 9, U.MUTED)
		U.label(card, Rect2(7, 37, 200, 15), "Медаль: %s  •  %d оч." % [_medal_text(GameData.medals[i]), GameData.records[i]], 10, U.TEXT)
		var b := U.button(card, Rect2(7, 55, 200, 27), "Закрыто" if is_locked else "В путь", _start_route.bind(i), not is_locked, 11)
		b.disabled = is_locked
		b.name = "Route%d" % (i + 1)

func _medal_text(medal: int) -> String:
	return ["—", "бронза", "серебро", "золото"][clampi(medal, 0, 3)]

func _show_help() -> void:
	_clear("help")
	_header("Как играть", "Сакура бежит сама. Управление одной кнопкой.", _show_home)
	U.panel(chrome, Rect2(24, 70, 431, 175), Color("#284d5d"))
	U.label(chrome, Rect2(36, 73, 407, 40), "Прыжок: коснитесь экрана или нажмите Пробел / ↑. Зажмите дольше для высокого прыжка.", 12)
	U.label(chrome, Rect2(36, 116, 407, 37), "Собирайте конверты. У золотого почтового ящика письма отправятся адресату автоматически.", 12)
	U.label(chrome, Rect2(36, 155, 407, 34), "Перепрыгивайте препятствия, собирайте марки. Три доставки открывают следующий маршрут.", 12)
	U.label(chrome, Rect2(36, 192, 407, 42), "Сердца защищают от ошибок. На удачной доставке сохраняется контрольная точка. Пауза — в правом верхнем углу.", 11, U.MUTED)

func _show_settings() -> void:
	_clear("settings")
	_header("Настройки", "Все изменения сохраняются на устройстве", _show_home)
	_setting_controls = Control.new()
	_setting_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome.add_child(_setting_controls)
	_setting_controls.position = Vector2(24, 62)
	_setting_controls.size = Vector2(432, 188)
	U.label(_setting_controls, Rect2(3, 1, 156, 30), "Сложность", 12)
	for i in 3:
		U.button(_setting_controls, Rect2(161 + i * 89, 2, 85, 27), ["Лёгкая", "Обычная", "Сложная"][i], _set_difficulty.bind(i), i == GameData.difficulty, 10)
	_slider(_setting_controls, "Звук игры", 36, GameData.effects_volume, _set_effects)
	_slider(_setting_controls, "Реплики", 68, GameData.voice_volume, _set_voice)
	U.button(_setting_controls, Rect2(3, 101, 209, 30), "Меньше движения: %s" % ("да" if GameData.reduced_motion else "нет"), _toggle_motion, GameData.reduced_motion, 10)
	U.button(_setting_controls, Rect2(219, 101, 209, 30), "Субтитры: %s" % ("да" if GameData.subtitles else "нет"), _toggle_subtitles, GameData.subtitles, 10)
	U.button(_setting_controls, Rect2(3, 145, 425, 35), "Обновить игру", _show_update, true, 13).name = "UpdateButton"

func _slider(parent: Node, title: String, y: int, value: float, changed: Callable) -> void:
	U.label(parent, Rect2(3, y, 155, 29), title, 12)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 1
	s.step = 0.05
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	parent.add_child(s)
	s.position = Vector2(163, y + 1)
	s.size = Vector2(262, 28)
	s.value_changed.connect(changed)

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
	GameData.configure_run("story", index)
	_start_game()

func _start_endless() -> void:
	GameData.configure_run("endless")
	_start_game()

func _start_game() -> void:
	if _leaving: return
	_leaving = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _exit_game() -> void:
	if not _leaving:
		_leaving = true
		GameData.save_progress()
		get_tree().quit()

func _go_back() -> void:
	match current_screen:
		"home": _show_exit()
		"update": _show_settings()
		_: _show_home()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_go_back()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_go_back()
			get_viewport().set_input_as_handled()
		elif current_screen == "home" and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_show_routes()
			get_viewport().set_input_as_handled()
