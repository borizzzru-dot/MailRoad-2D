extends RefCounted
## The same recorded repertoire is shared by menu captions and gameplay.
const MENU := {
	"hat": [
		{"id": "menu_hat", "line": "Ой, моя фуражка! Она должна сидеть ровно.", "emotion": "worried"},
		{"id": "menu_hat_2", "line": "Фуражка меня не подведёт!", "emotion": "happy"},
		{"id": "menu_hat_3", "line": "Ой! Чуть не потеряла её.", "emotion": "worried"},
	],
	"face": [
		{"id": "menu_face", "line": "Что такое? Я немного смущаюсь.", "emotion": "worried"},
		{"id": "menu_face_2", "line": "Чем могу помочь?", "emotion": "happy"},
		{"id": "menu_face_3", "line": "Ты меня смущаешь!", "emotion": "worried"},
	],
	"uniform": [
		{"id": "menu_uniform", "line": "Форма в порядке? Спасибо, я старалась!", "emotion": "happy"},
		{"id": "menu_uniform_2", "line": "Мне нравится моя форма.", "emotion": "happy"},
		{"id": "menu_uniform_3", "line": "Ох! Надо поправить форму.", "emotion": "worried"},
	],
	"hands": [
		{"id": "menu_hands", "line": "Мне неловко! Но я рада знакомству.", "emotion": "happy"},
		{"id": "menu_hands_2", "line": "Ой, щекотно!", "emotion": "worried"},
		{"id": "menu_hands_3", "line": "Ой, какие холодные руки!", "emotion": "happy"},
	],
	"bag": [
		{"id": "menu_bag", "line": "Берегу письма. Они очень важные.", "emotion": "happy"},
		{"id": "menu_bag_2", "line": "Там целая гора писем!", "emotion": "happy"},
		{"id": "menu_bag_3", "line": "Проверю, всё ли на месте.", "emotion": "worried"},
	],
	"shoes": [
		{"id": "menu_shoes", "line": "Удобные ботинки — мой секрет долгих маршрутов.", "emotion": "happy"},
		{"id": "menu_shoes_2", "line": "Эти ботинки готовы к маршруту!", "emotion": "celebrate"},
		{"id": "menu_shoes_3", "line": "С такими ботинками хоть на край света!", "emotion": "happy"},
	],
	"hair": [
		{"id": "menu_hair", "line": "Ой, мои волосы! Ветер их растрепал.", "emotion": "worried"},
		{"id": "menu_hair_2", "line": "Может, поправить хвостик?", "emotion": "worried"},
		{"id": "menu_hair_3", "line": "Люблю, когда дует ветер.", "emotion": "happy"},
	],
}
const HIT := [
	{"id": "game_hit_1", "line": "Ой, осторожнее!", "emotion": "hurt"},
	{"id": "game_hit_2", "line": "Ай! Смотри под ноги!", "emotion": "hurt"},
	{"id": "game_hit_3", "line": "Давай аккуратнее!", "emotion": "hurt"},
]
const DEATH := [
	{"id": "game_death_1", "line": "Очень жаль. Письма так и не доставлены.", "emotion": "worried"},
	{"id": "game_death_2", "line": "Как жаль... Не удалось закончить маршрут.", "emotion": "worried"},
	{"id": "game_death_3", "line": "Придётся начать сначала. Я постараюсь!", "emotion": "worried"},
	{"id": "game_death_4", "line": "Ох... В следующий раз я справлюсь!", "emotion": "worried"},
]

# A shuffled bag guarantees every reply is heard once per cycle. A refill
# never repeats the previous selection; unrelated route RNG is untouched.
var _decks: Dictionary = {}
var _last: Dictionary = {}

func next_line(zone: String, choices: Array) -> Dictionary:
	var deck: Array = _decks.get(zone, [])
	if deck.is_empty():
		for i in choices.size():
			deck.append(i)
		deck.shuffle()
		if deck.size() > 1 and deck[-1] == _last.get(zone, -1):
			var temp: int = deck[-1]
			deck[-1] = deck[0]
			deck[0] = temp
	var selected: int = deck.pop_back()
	_decks[zone] = deck
	_last[zone] = selected
	return choices[selected]

static func clip_for(reaction: Dictionary) -> AudioStream:
	var path := "res://assets/voices/%s.ogg" % reaction.id
	return load(path) as AudioStream if ResourceLoader.exists(path) else null
