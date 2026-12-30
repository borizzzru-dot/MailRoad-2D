extends Node
## One local save, keeping legacy v13 endless score intact.
const SAVE_PATH := "user://save.cfg"
const LEVELS := [
	{"name": "Первый маршрут", "district": "Утренний квартал", "weather": "Солнечно", "length": 3150.0, "speed": 160.0, "seed": 1014, "description": "Первый день Сакуры в городской почте. Разнесите письма по трём адресам."},
	{"name": "Сакуровый парк", "district": "Весенний парк", "weather": "Облачно", "length": 3800.0, "speed": 176.0, "seed": 2029, "description": "Открытка с таинственным адресом приводит Сакуру в цветущий парк."},
	{"name": "Письмо под дождём", "district": "Набережная", "weather": "Дождь", "length": 4500.0, "speed": 192.0, "seed": 3043, "description": "Дождь, ветер и долгожданная встреча у речной станции."},
	{"name": "Вечерний вокзал", "district": "Сумерки", "weather": "Вечер", "length": 5100.0, "speed": 208.0, "seed": 4057, "description": "Последний маршрут связывает судьбы соседей и их маленькой почты."}
]
const DIALOGUES := [
	[["Сакура","Я Сакура. Сегодня мой первый маршрут в этом городе!"],
	["Начальница почты","Добро пожаловать! Если мы успеем доставить письма, наш участок останется открытым."],
	["Сакура","Тогда начнём. Ни одно письмо не останется без адресата."],
	["Сакура","Все письма на месте. А что это за конверт без марки?"]],
	[["Сакура","В парке пахнет весной. Кажется, адрес на старом конверте ведёт сюда."],
	["Садовник","Помню этот почерк! Автор письма давно работал на набережной."],
	["Сакура","Спасибо! Соберу открытки и отнесу их жителям."],
	["Сакура","Следующая остановка — набережная!"]],
	[["Сакура","Начался дождь. Главное — не промочить письма."],
	["Смотритель","Да, это письмо ждали много лет. Его получатель у вечернего поезда."],
	["Сакура","Значит, ещё не поздно. Я успею на вокзал!"],
	["Сакура","Дождь стихает. Осталось совсем немного."]],
	[["Сакура","Последний адрес. Надеюсь, поезд ещё здесь."],
	["Пассажирка","Это письмо от моей старой подруги! Я думала, она меня забыла."],
	["Начальница почты","Жители решили помочь нашему участку. Благодаря тебе почта продолжит работать!"],
	["Сакура","Каждое письмо — маленькая история. Завтра будет новый маршрут!"]]
]
var unlocked := 0
var endless_best := 0
var records: Array[int] = [0, 0, 0, 0]
var medals: Array[int] = [0, 0, 0, 0]
var difficulty := 1
var effects_volume := 0.8
var voice_volume := 1.0
var reduced_motion := false
var subtitles := true
var mode := "story"
var route := 0
var skip_intro := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save()
	for bus in ["Эффекты", "Реплики"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.get_bus_count() - 1, bus)
	apply_audio()


func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	endless_best = maxi(0, int(cfg.get_value("game", "best", 0)))
	unlocked = clampi(int(cfg.get_value("story", "unlocked", 0)), 0, LEVELS.size() - 1)
	for i in LEVELS.size():
		records[i] = maxi(0, int(cfg.get_value("story", "score_%d" % i, 0)))
		medals[i] = clampi(int(cfg.get_value("story", "medal_%d" % i, 0)), 0, 3)
	difficulty = clampi(int(cfg.get_value("settings", "difficulty", 1)), 0, 2)
	effects_volume = clampf(float(cfg.get_value("settings", "effects", 0.8)), 0.0, 1.0)
	voice_volume = clampf(float(cfg.get_value("settings", "voice", 1.0)), 0.0, 1.0)
	reduced_motion = bool(cfg.get_value("settings", "reduced_motion", false))
	subtitles = bool(cfg.get_value("settings", "subtitles", true))


func save_progress() -> bool:
	var cfg := ConfigFile.new()
	# Do not remove unknown legacy keys from a user's existing save.
	cfg.load(SAVE_PATH)
	cfg.set_value("game", "best", endless_best)
	cfg.set_value("story", "unlocked", unlocked)
	for i in LEVELS.size():
		cfg.set_value("story", "score_%d" % i, records[i])
		cfg.set_value("story", "medal_%d" % i, medals[i])
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "effects", effects_volume)
	cfg.set_value("settings", "voice", voice_volume)
	cfg.set_value("settings", "reduced_motion", reduced_motion)
	cfg.set_value("settings", "subtitles", subtitles)
	var err := cfg.save(SAVE_PATH + ".tmp")
	if err != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_PATH + ".tmp"), ProjectSettings.globalize_path(SAVE_PATH)) == OK


func configure_run(new_mode: String, new_route: int = 0, no_intro: bool = false) -> void:
	mode = "endless" if new_mode == "endless" else "story"
	route = clampi(new_route, 0, LEVELS.size() - 1)
	skip_intro = no_intro


func save_record(score: int) -> void:
	if mode == "endless" and score > endless_best:
		endless_best = score
		save_progress()


func finish_route(index: int, score: int, medal: int, success: bool) -> void:
	if not success or index < 0 or index >= LEVELS.size():
		return
	records[index] = maxi(records[index], score)
	medals[index] = maxi(medals[index], clampi(medal, 1, 3))
	unlocked = maxi(unlocked, mini(index + 1, LEVELS.size() - 1))
	save_progress()


func speed_multiplier() -> float:
	return [0.85, 1.0, 1.12][difficulty]


func max_health() -> int:
	return [4, 3, 2][difficulty]


func apply_audio() -> void:
	for spec in [["Эффекты", effects_volume], ["Реплики", voice_volume]]:
		var idx := AudioServer.get_bus_index(spec[0])
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, spec[1])))
			AudioServer.set_bus_mute(idx, spec[1] <= 0.0)
