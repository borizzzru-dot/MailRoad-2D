extends RefCounted
## Deterministic layouts; each segment has 4 safe ground letters and 2 optional stamps.
## Hazard spacing leaves a full jump and landing interval even on hard speed.
const SEGMENTS := 3
const REQUIRED := 3
const START := 80.0

static func campaign(chapter: int, length: float) -> Dictionary:
	var entries: Array[Dictionary] = []
	var goals: Array[float] = []
	var segment := length / SEGMENTS
	var rng := RandomNumberGenerator.new()
	rng.seed = 81414 + chapter * 119
	for section in SEGMENTS:
		var x := START + section * segment
		var goal := x + segment - 40.0
		goals.append(goal)
		# Safe letters sit on the approach/landing zones, never inside hazards.
		for ratio in [0.10, 0.32, 0.56, 0.80, 0.90]:
			entries.append({"kind":"mail", "x":x + segment * ratio, "y":220.0})
		var ratios: Array = [0.20, 0.43, 0.69]
		if chapter >= 2:
			ratios = [0.19, 0.43, 0.67]
		for ratio in ratios:
			var pool: Array = [[0, 1, 2, 3], [1, 3, 4, 2], [4, 5, 3], [0, 1, 3, 5]][chapter]
			var kind: int = pool[rng.randi_range(0, pool.size() - 1)]
			entries.append({"kind":"hazard", "x":x + segment * ratio, "obstacle":kind})
		for ratio in [0.21, 0.66]:
			entries.append({"kind":"stamp", "x":x + segment * ratio + 12.0, "y":169.0})
	entries.sort_custom(func(a, b): return a.x < b.x)
	return {"entries": entries, "goals": goals}

static func endless_batch(start_x: float, rng: RandomNumberGenerator) -> Array[Dictionary]:
	return [
		{"kind":"mail", "x":start_x + 55, "y":220.0},
		{"kind":"hazard", "x":start_x + 150, "obstacle":rng.randi_range(0, 5)},
		{"kind":"stamp", "x":start_x + 160, "y":169.0},
		{"kind":"mail", "x":start_x + 275, "y":220.0}
	]
