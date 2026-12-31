extends RefCounted
## Prices are in local, earned coins only. No network or paid items.
const STORY_REWARD := 12
const ENDLESS_POINTS := 10
const SKINS := ["post", "mint", "blossom", "eclipse"]
const PETS := ["snow", "shiba", "coal"]
const ITEMS := {
	"post": {"title":"Почта", "cost":0, "shade":"182442", "mid":"23568c", "light":"7accf6"},
	"mint": {"title":"Морская волна", "cost":12, "shade":"112e47", "mid":"108f88", "light":"a4ffdd"},
	"blossom": {"title":"Цветущая вишня", "cost":24, "shade":"491b43", "mid":"bc4174", "light":"ffd2bd"},
	"eclipse": {"title":"Звёздная ночь", "cost":42, "shade":"221748", "mid":"6550bc", "light":"c3beff"},
	"snow": {"title":"Снежок", "cost":0},
	"shiba": {"title":"Рыжик", "cost":18},
	"coal": {"title":"Уголёк", "cost":36}
}

static func coins_text(amount: int) -> String:
	if amount % 100 not in [11,12,13,14]:
		if amount % 10 == 1: return "%d монета" % amount
		if amount % 10 in [2,3,4]: return "%d монеты" % amount
	return "%d монет" % amount
