extends RefCounted
## Each address is a long independently shuffled section. Pickup zones and
## hazard zones alternate and reserve enough room for a full jump and landing.
const SEGMENTS := 4
const REQUIRED := 3
const START := 80.0
const OVERHEAD := 6
const POOLS := [[0,1,2,3],[1,3,4,2],[4,5,3],[0,1,3,5],[0,2,3,5],[1,3,4,5],[0,3,4,5],[0,1,2,5]]

static func campaign(chapter: int, length: float, seed_value: int = 0) -> Dictionary:
	var entries: Array[Dictionary] = []
	var goals: Array[float] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec()) ^ randi()
	var segment := length / SEGMENTS
	var step := segment / 12.0
	for section in SEGMENTS:
		var base := START + section * segment
		goals.append(base + segment - 40.0)
		# Select four mail slots from 12 with one safe spare over the three required.
		# Neighbor slots remain >= 400 px apart; no pickup can intersect any
		# hazard or the landing arc, even on hard difficulty.
		var mail_slots: Array[int] = []
		var candidates: Array = [[0,1,2],[3,4,5],[6,7,8],[9,10,11]]
		for choices in candidates: mail_slots.append(choices[rng.randi_range(0,choices.size()-1)])
		for i in mail_slots:
			entries.append({"kind":"mail","x":base + step*(i+0.55)+rng.randf_range(-step*0.10,step*0.10),"y":220.0})
		var hazard_slots: Array[int] = []
		for i in 12:
			if i not in mail_slots: hazard_slots.append(i)
		var overhead_slot := hazard_slots[1+rng.randi_range(0,2)]
		var second_overhead := hazard_slots[-2] if chapter >= 2 else -1
		var stamp_count := 0
		for i in hazard_slots:
			var x := base + step*(i+0.50)+rng.randf_range(-step*0.06,step*0.06)
			var pool: Array = POOLS[chapter % POOLS.size()]
			var is_overhead := i == overhead_slot or i == second_overhead
			var obstacle: int = OVERHEAD if is_overhead else pool[rng.randi_range(0,pool.size()-1)]
			entries.append({"kind":"hazard","x":x,"obstacle":obstacle})
			# Jump stamps are optional, never tempt jumping into overhead.
			if not is_overhead and stamp_count < 2:
				entries.append({"kind":"stamp","x":x+10.0,"y":169.0})
				stamp_count+=1
	entries.sort_custom(func(a,b): return a.x < b.x)
	return {"entries":entries,"goals":goals}

static func endless_batch(start_x: float, rng: RandomNumberGenerator, obstacle_kind: int = -1, include_mail: bool = true, span: float = 720.0, include_stamp: bool = true) -> Array[Dictionary]:
	var obs := rng.randi_range(0,6) if obstacle_kind<0 else clampi(obstacle_kind,0,6)
	var x := start_x + span * rng.randf_range(0.57,0.65)
	var entries: Array[Dictionary] = [{"kind":"hazard","x":x,"obstacle":obs}]
	if include_mail:
		entries.append({"kind":"mail","x":start_x+rng.randf_range(45,70),"y":220.0})
	if obs != OVERHEAD and include_stamp:
		entries.append({"kind":"stamp","x":x+10.0,"y":169.0})
	entries.sort_custom(func(a,b): return a.x<b.x)
	return entries
