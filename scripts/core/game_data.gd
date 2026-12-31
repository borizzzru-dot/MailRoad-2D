extends Node
## One local save, keeping legacy v13 endless score intact.
const SAVE_PATH := "user://save.cfg"
const CAMPAIGN_SECONDS := 120.0
const CAMPAIGN_START_SPEED := 180.0
const CAMPAIGN_FINAL_SPEEDS := [270.0,300.0,330.0]
const CAMPAIGN_GATE_SECONDS := CAMPAIGN_SECONDS / 4.0
const LEVELS := [
	{"name": "Первый маршрут", "district": "Утренний квартал", "weather": "Солнечно", "length":28800.0,"speed":180.0, "seed": 1014, "description": "Первый день Сакуры в городской почте. Разнесите письма по четырём адресам."},
	{"name": "Сакуровый парк", "district": "Весенний парк", "weather": "Облачно", "length":28800.0,"speed":180.0, "seed": 2029, "description": "Открытка с таинственным адресом приводит Сакуру в цветущий парк."},
	{"name": "Письмо под дождём", "district": "Набережная", "weather": "Дождь", "length":28800.0,"speed":180.0, "seed": 3043, "description": "Дождь, ветер и долгожданная встреча у речной станции."},
	{"name": "Вечерний вокзал", "district": "Сумерки", "weather": "Вечер", "length":28800.0,"speed":180.0, "seed": 4057, "description": "Последний маршрут связывает судьбы соседей и их маленькой почты."},
	{"name":"Рыночная площадь","district":"Торговый квартал","weather":"Солнечно","length":28800.0,"speed":180.0,"description":"Приглашения к городскому празднику. Помогите пекарю и соседям."},
	{"name":"Горный пригород","district":"Горная улица","weather":"Облачно","length":28800.0,"speed":180.0,"description":"Срочная почта врачу и жителям дальнего пригорода."},
	{"name":"Старый порт","district":"Причалы","weather":"Дождь","length":28800.0,"speed":180.0,"description":"Привезите долгожданные письма семьям моряков."},
	{"name":"Праздничный центр","district":"Главная площадь","weather":"Вечер","length":28800.0,"speed":180.0,"description":"Объедините восемь районов города на большом празднике."},
	{"name":"Москва","district":"Кремль и Красная площадь","weather":"Солнечно","length":28800.0,"speed":180.0,"seed":11019,"scenery":11,"description":"Отнесите письма жителям столицы: Кремль, Красная площадь, набережная Москвы-реки."},
	{"name":"Йошкар-Ола","district":"Набережная Брюгге","weather":"Облачно","length":28800.0,"speed":180.0,"seed":12023,"scenery":12,"description":"Доставьте открытки вдоль Малой Кокшаги и на Патриаршую площадь."}
]
const DIALOGUES := [
	[["Сакура","Я Сакура. Сегодня мой первый маршрут в этом городе!"],
	["Начальница почты","Добро пожаловать! Если мы успеем доставить письма, наш участок останется открытым."],
	["Сакура","Тогда начнём. Ни одно письмо не останется без адресата."],
	["Сакура","Все письма на месте. А что это за конверт без марки?"],
	["Сакура","Первое письмо доставлено! Ура, у меня получилось!"],
	["Начальница почты","Молодец, Сакура. Не спеши на поворотах, впереди ещё несколько домов."],
	["Сакура","Поняла! Буду внимательнее."]],
	[["Сакура","В парке пахнет весной. Кажется, адрес на старом конверте ведёт сюда."],
	["Садовник","Помню этот почерк! Автор письма давно работал на набережной."],
	["Сакура","Спасибо! Соберу открытки и отнесу их жителям."],
	["Сакура","Следующая остановка — набережная!"],
	["Садовник","Смотри, сакура раскрыла свои первые цветы. Какой чудесный день!"],
	["Сакура","Как красиво! Я запомню это место."],
	["Садовник","Жители парка уже ждут свои открытки. Удачи тебе!"]],
	[["Сакура","Начался дождь. Главное — не промочить письма."],
	["Смотритель","Да, это письмо ждали много лет. Его получатель у вечернего поезда."],
	["Сакура","Значит, ещё не поздно. Я успею на вокзал!"],
	["Сакура","Дождь стихает. Осталось совсем немного."],
	["Сакура","Ох, какой сильный ветер! Но я не сдамся."],
	["Смотритель","Не бойся дождя. Под навесом можно пройти, если пригнуться."],
	["Сакура","Спасибо за совет! Теперь я знаю, как добраться до причала."]],
	[["Сакура","Последний адрес. Надеюсь, поезд ещё здесь."],
	["Пассажирка","Это письмо от моей старой подруги! Я думала, она меня забыла."],
	["Начальница почты","Жители решили помочь нашему участку. Благодаря тебе почта продолжит работать!"],
	["Сакура","Каждое письмо — маленькая история. Завтра будет новый маршрут!"],
	["Пассажирка","Я так волнуюсь. Неужели письмо всё-таки нашлось?"],
	["Сакура","Да, оно у меня! Осторожно, конверт очень старый."],
	["Пассажирка","Спасибо тебе, дорогая. Теперь я снова верю в чудеса."]],
	[["Сакура","Сегодня я возьму маршрут по рыночной площади. Здесь всегда кипит жизнь!"],
	["Пекарь","Спасибо, Сакура! Теперь я знаю, когда приедет мука. Без твоего письма мы бы не успели к празднику."],
	["Сакура","Я помогу соседям подготовиться. Отнесу приглашения дальше!"],
	["Сакура","Рынок готов к празднику. Остались адреса в горном пригороде."],
	["Пекарь","Пахнет свежим хлебом! Заходи, когда закончишь маршрут."],
	["Сакура","Обязательно! Я уже почти добралась до следующих адресов."],
	["Пекарь","Ты настоящий друг нашего квартала!"]],
	[["Сакура","За холмом новый район. Дорога непростая, зато столько интересных мест!"],
	["Врач","Эти письма очень важны. Спасибо, что добралась до нас!"],
	["Сакура","Я стала увереннее. Даже длинный маршрут уже не пугает."],
	["Сакура","Все адреса найдены. Пора к старому порту!"],
	["Врач","Возможно, дорога будет трудной. Береги себя, хорошо?"],
	["Сакура","Конечно! Я стану сильнее с каждым маршрутом."],
	["Врач","Как приятно видеть твою улыбку! Спасибо за помощь."]],
	[["Сакура","У воды поднялся ветер. Буду беречь сумку и письма."],
	["Капитан","Много лет я плавал по морям, а теперь жду весточки от семьи."],
	["Сакура","Вот ваше письмо! Увидимся на городском празднике."],
	["Сакура","Теперь у меня есть приглашение для всего города."],
	["Капитан","Ах, родной берег! Здесь даже шторм кажется добрым."],
	["Сакура","Я переживала, что ветер помешает доставить письма. Но они целы!"],
	["Капитан","Отличная работа! В порту тебя теперь все знают."]],
	[["Сакура","На главной площади зажигаются фонари. Последний маршрут!"],
	["Мэр","Сакура, ты связала все районы города. Мы благодарны тебе за заботу."],
	["Сакура","Теперь я понимаю: работа почтальона — не только доставка, но и дружба."],
	["Сакура","Завтра начнётся новая история. И я с радостью отправлюсь в путь!"],
	["Мэр","Посмотри, жители украсили площадь ради нашего праздника!"],
	["Сакура","Не могу поверить, сколько друзей я нашла в этом городе."],
	["Мэр","Сегодня весь город благодарит тебя. Эта победа твоя!"]],
	[["Сакура", "Москва! Вот и Кремль. Сегодня меня ждут новые адреса."], ["Начальница почты", "Передай письма жителям столицы. Удачи на маршруте!"], ["Сакура", "Куранты бьют. Пора спешить!"], ["Сакура", "Все письма доставлены! Следующий город — Йошкар-Ола."], ["Сакура", "Как красиво переливаются купола собора!"], ["Начальница почты", "Ещё несколько адресов у Москвы-реки."], ["Сакура", "Успею! Спасибо, Москва, за этот чудесный день."]],
	[["Сакура", "Йошкар-Ола встречает меня яркими домиками у реки."], ["Начальница почты", "На набережной тебя ждут открытки и письма."], ["Сакура", "Я найду каждый адрес. У нас всё получится!"], ["Сакура", "До свидания, Йошкар-Ола! Письма теперь у жителей."], ["Сакура", "Как приятно гулять у реки!"], ["Начальница почты", "Патриаршая площадь. Там последняя доставка."], ["Сакура", "Уже близко! Мне очень понравился этот город."]]
]
const QUESTS := [
	{"type":"stamps","goal":3,"name":"Марки для коллекции"},
	{"type":"letters","goal":14,"name":"Открытки для парка"},
	{"type":"ducks","goal":5,"name":"Безопасный проход"},
	{"type":"hits","goal":3,"name":"Сберечь старое письмо"},
	{"type":"letters","goal":15,"name":"Приглашения соседям"},
	{"type":"stamps","goal":5,"name":"Горные открытки"},
	{"type":"ducks","goal":7,"name":"Под портовыми навесами"},
	{"type":"hits","goal":2,"name":"Безупречный праздник"},
	{"type":"letters","goal":15,"name":"Столичные письма"},
	{"type":"ducks","goal":6,"name":"Безопасный путь к площади"}
]
var unlocked := 0
var endless_best := 0
var records: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var medals: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var difficulty := 1
var effects_volume := 0.8
var voice_volume := 1.0
var reduced_motion := false
var subtitles := true
var mode := "story"
var route := 0
var skip_intro := false
var run_seed: int = 0
var resume_route: bool = false
var route_checkpoint: Dictionary = {}
var route_difficulty := 1
var total_deliveries := 0
var total_stamps := 0
var quest_medals: Array[bool] = [false,false,false,false,false,false,false,false,false,false]
var xp := 0

const Wardrobe := preload("res://scripts/core/wardrobe.gd")
var coins := 0
var owned: Array[String] = ["post", "snow"]
var skin_id := "post"
var pet_id := "snow"
var run_earnings := 0

func _load_wardrobe(cfg: ConfigFile) -> void:
	# Returning players receive a one-time credit for completed districts.
	# A legitimate zero balance always wins over the migration default.
	coins = maxi(0, int(cfg.get_value("wardrobe", "coins", completed_routes() * Wardrobe.STORY_REWARD)))
	owned.assign(["post", "snow"])
	var inventory = cfg.get_value("wardrobe", "owned", [])
	if inventory is Array or inventory is PackedStringArray:
		for item in inventory:
			if item is String and item in Wardrobe.ITEMS and item not in owned:
				owned.append(item)
	skin_id = str(cfg.get_value("wardrobe", "skin", "post"))
	pet_id = str(cfg.get_value("wardrobe", "pet", "snow"))
	if skin_id not in Wardrobe.SKINS or skin_id not in owned:
		skin_id = "post"
	if pet_id not in Wardrobe.PETS or pet_id not in owned:
		pet_id = "snow"


func buy_or_equip(item: String) -> bool:
	if item not in Wardrobe.ITEMS:
		return false
	if item == skin_id or item == pet_id:
		return true
	var price := 0 if item in owned else int(Wardrobe.ITEMS[item].cost)
	if price > coins:
		return false
	var old_skin := skin_id
	var old_pet := pet_id
	var purchased := item not in owned
	coins -= price
	if purchased:
		owned.append(item)
	if item in Wardrobe.PETS:
		pet_id = item
	else:
		skin_id = item
	if save_progress():
		return true
	# A failed atomic save must never charge for an unavailable item.
	coins += price
	skin_id = old_skin
	pet_id = old_pet
	if purchased:
		owned.erase(item)
	return false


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
	if medals[3] > 0: unlocked = maxi(unlocked, 4)
	if medals[7] > 0: unlocked = maxi(unlocked, 8)
	if medals[8] > 0: unlocked = maxi(unlocked, 9)
	# Migrate existing medal/score arrays and infer earned experience once.
	xp = maxi(0, int(cfg.get_value("progress", "xp", completed_routes() * 150)))
	total_deliveries = maxi(0, int(cfg.get_value("progress", "deliveries", completed_routes() * 3)))
	total_stamps = maxi(0, int(cfg.get_value("progress", "stamps", 0)))
	_load_wardrobe(cfg)
	route_checkpoint.clear()
	for i in LEVELS.size():
		quest_medals[i] = bool(cfg.get_value("story","quest_%d"%i,false))
	var checkpoint_schema := int(cfg.get_value("checkpoint", "schema", 0))
	if checkpoint_schema in [15,16]:
		var saved = cfg.get_value("checkpoint", "state", {})
		if saved is Dictionary and int(saved.get("route", -1)) >= 0 and int(saved.get("route", -1)) < LEVELS.size() and int(saved.get("delivered", 0)) > 0 and int(saved.get("delivered", 0)) < 4:
			route_checkpoint = saved.duplicate(true)
			var diff := clampi(int(route_checkpoint.get("difficulty",1)),0,2)
			var saved_health := clampi(int(route_checkpoint.get("hearts", [4,3,2][diff])),0,[4,3,2][diff])
			if saved_health == 0:
				route_checkpoint.clear()
			else:
				route_checkpoint.hearts=saved_health
				# v15 used shorter equal-distance gates and a rank health bonus.
				# Preserve completed addresses/score/seed, map progress to the new
				# exact 30-second checkpoints instead of using old world pixels.
				# Both schemas use canonical new temporal checkpoints; this
				# also bounds malformed or stale coordinates on reload.
				route_checkpoint.elapsed=float(route_checkpoint.delivered)*CAMPAIGN_GATE_SECONDS
				route_checkpoint.x=80.0+campaign_distance_at(route_checkpoint.elapsed,diff)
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
	cfg.set_value("wardrobe", "coins", coins)
	cfg.set_value("wardrobe", "owned", owned)
	cfg.set_value("wardrobe", "skin", skin_id)
	cfg.set_value("wardrobe", "pet", pet_id)
	cfg.set_value("story", "unlocked", unlocked)
	for i in LEVELS.size():
		cfg.set_value("story", "score_%d" % i, records[i])
		cfg.set_value("story", "medal_%d" % i, medals[i])
		cfg.set_value("story","quest_%d"%i,quest_medals[i])
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "deliveries", total_deliveries)
	cfg.set_value("progress", "stamps", total_stamps)
	cfg.set_value("checkpoint", "schema", 16)
	cfg.set_value("checkpoint", "state", route_checkpoint)
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "effects", effects_volume)
	cfg.set_value("settings", "voice", voice_volume)
	cfg.set_value("settings", "reduced_motion", reduced_motion)
	cfg.set_value("settings", "subtitles", subtitles)
	var err := cfg.save(SAVE_PATH + ".tmp")
	if err != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_PATH + ".tmp"), ProjectSettings.globalize_path(SAVE_PATH)) == OK


func configure_run(new_mode: String, new_route: int = 0, no_intro: bool = false, continue_saved: bool = false) -> void:
	run_earnings = 0
	mode = "endless" if new_mode == "endless" else "story"
	route = clampi(new_route, 0, LEVELS.size() - 1)
	skip_intro = no_intro
	resume_route = continue_saved and can_resume(route)
	if resume_route:
		run_seed = int(route_checkpoint.seed)
		route_difficulty = clampi(int(route_checkpoint.get("difficulty", difficulty)), 0, 2)
		skip_intro = true
	else:
		run_seed = int(Time.get_ticks_usec()) ^ randi()
		route_difficulty = difficulty
		if mode == "story" and can_resume(route):
			route_checkpoint.clear()
			save_progress()


func save_record(score: int) -> void:
	if mode != "endless":
		return
	var earned := floori(maxi(0, score) / float(Wardrobe.ENDLESS_POINTS))
	if score > endless_best or earned > run_earnings:
		coins += maxi(0, earned - run_earnings)
		run_earnings = maxi(run_earnings, earned)
		endless_best = maxi(score, endless_best)
		save_progress()


func finish_route(index: int, score: int, medal: int, success: bool, delivered_count: int = 4, stamp_count: int = 0, bonus_quest: bool = false) -> void:
	if not success or index < 0 or index >= LEVELS.size():
		return
	if run_earnings == 0:
		run_earnings = Wardrobe.STORY_REWARD
		coins += run_earnings
	var old_medal := medals[index]
	var old_score := records[index]
	xp += (150 if old_medal == 0 else 20) + floori(maxi(0, score - old_score) / 8.0) + maxi(0, medal - old_medal) * 30
	total_deliveries += delivered_count
	total_stamps += stamp_count
	if bonus_quest and not quest_medals[index]:
		quest_medals[index] = true
		xp += 80
	if can_resume(index):
		route_checkpoint.clear()
	records[index] = maxi(records[index], score)
	medals[index] = maxi(medals[index], clampi(medal, 1, 3))
	unlocked = maxi(unlocked, mini(index + 1, LEVELS.size() - 1))
	save_progress()


func speed_multiplier() -> float:
	return [0.85, 1.0, 1.12][route_difficulty]


func max_health() -> int:
	return [4, 3, 2][route_difficulty]


func apply_audio() -> void:
	for spec in [["Эффекты", effects_volume], ["Реплики", voice_volume]]:
		var idx := AudioServer.get_bus_index(spec[0])
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, spec[1])))
			AudioServer.set_bus_mute(idx, spec[1] <= 0.0)


func completed_routes() -> int:
	return medals.filter(func(x): return x > 0).size()

func rank() -> int:
	return clampi(1 + floori(xp / 350.0), 1, 8)

func rank_name() -> String:
	return ["Стажёр", "Почтальон", "Знаток района", "Опытный курьер", "Проводник города", "Мастер доставки", "Друг города", "Легенда почты"][rank() - 1]

func can_resume(index: int) -> bool:
	return not route_checkpoint.is_empty() and int(route_checkpoint.get("route", -1)) == index

func store_checkpoint(state: Dictionary) -> void:
	route_checkpoint = state.duplicate(true)
	route_checkpoint.seed = run_seed
	route_checkpoint.route = route
	route_checkpoint.difficulty = route_difficulty
	save_progress()


func scenery_id(index: int) -> int:
	var i := clampi(index, 0, LEVELS.size()-1)
	return int(LEVELS[i].get("scenery", i+1))

func campaign_speed_at(seconds: float, diff: int = -1) -> float:
	var d := route_difficulty if diff<0 else clampi(diff,0,2)
	return lerpf(CAMPAIGN_START_SPEED,CAMPAIGN_FINAL_SPEEDS[d],clampf(seconds/CAMPAIGN_SECONDS,0.0,1.0))

func campaign_distance_at(seconds: float, diff: int = -1) -> float:
	var d := route_difficulty if diff<0 else clampi(diff,0,2)
	var t := clampf(seconds,0.0,CAMPAIGN_SECONDS)
	return CAMPAIGN_START_SPEED*t + (float(CAMPAIGN_FINAL_SPEEDS[d])-CAMPAIGN_START_SPEED)*t*t/(2.0*CAMPAIGN_SECONDS)

func campaign_length(diff: int = -1) -> float:
	return campaign_distance_at(CAMPAIGN_SECONDS,diff)
