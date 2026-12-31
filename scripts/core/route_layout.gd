extends RefCounted
## Four temporal districts of exactly 30 seconds; distances increase as the
## character accelerates. Four safe letters per delivery, three required.
const SEGMENTS := 4
const REQUIRED := 3
const START := 80.0
const OVERHEAD := 6
const HAWK := 7
const BOARD := 8
const PUDDLE := 4
const OBSTACLE_TYPES := 9
const SIGNATURES := ["Gezzavi","Al29BUYO"]
const CAMPAIGN_SECONDS := 120.0
const BASE_SPEED := 180.0
const POOLS := [[0,1,2,3],[1,3,4,2],[4,5,3],[0,1,3,5],[0,2,3,5],[1,3,4,5],[0,3,4,5],[0,1,2,5],[0,2,3,4,5],[1,2,3,4,5]]

static func is_duck_kind(kind: int) -> bool:
	return kind == OVERHEAD or kind == HAWK

static func x_at_time(t: float, length: float) -> float:
	# Integral of linearly increasing velocity. length specifies the
	# difficulty's final distance and allows exactly 120 active seconds.
	var t0 := clampf(t,0.0,CAMPAIGN_SECONDS)
	return START + BASE_SPEED*t0 + (length-BASE_SPEED*CAMPAIGN_SECONDS)*pow(t0/CAMPAIGN_SECONDS,2.0)

static func campaign(chapter: int, length: float, seed_value: int = 0) -> Dictionary:
	var entries: Array[Dictionary] = []
	var goals: Array[float] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec()) ^ randi()
	# 1.2 times the v17 encounters per minute, rounding the *whole*
	# route, not each quadrant. Keep the same four letters per stop.
	var total := roundi((60 + chapter % 3 * 4) * 1.2 * CAMPAIGN_SECONDS / 180.0)
	var section_time := CAMPAIGN_SECONDS/SEGMENTS
	for section in SEGMENTS:
		var slots := 4 + floori(total / 4.0) + (1 if section < total % 4 else 0)
		var step := section_time / slots
		var t0 := section*section_time
		goals.append(x_at_time(t0+section_time,length))
		var mail_slots: Array[int] = []
		for j in 4:
			var lo:=floori(j*slots/4.0)
			var hi:=floori((j+1)*slots/4.0)-1
			mail_slots.append(rng.randi_range(lo,hi))
		for i in mail_slots:
			var t:=t0+step*(i+0.5)+rng.randf_range(-step*0.08,step*0.08)
			entries.append({"kind":"mail","x":x_at_time(t,length),"y":220.0,"t":t})
		var hazard_slots: Array[int] = []
		for i in slots:
			if i not in mail_slots: hazard_slots.append(i)
		# Guaranteed duck obstacles; hawks never share a jump-stamp slot.
		var overhead_slots: Array[int] = [hazard_slots[2+rng.randi_range(0,1)]]
		if chapter>=2: overhead_slots.append(hazard_slots[-3])
		var hawk_slots: Array[int] = [hazard_slots[6+rng.randi_range(0,1)]]
		if chapter>=4: hawk_slots.append(hazard_slots[-4])
		var boards: Array[int] = [hazard_slots[4]]
		if chapter >= 3: boards.append(hazard_slots[-2])
		var stamp_count:=0
		for i in hazard_slots:
			var t:=t0+step*(i+0.5)+rng.randf_range(-step*0.06,step*0.06)
			var x:=x_at_time(t,length)
			var pool: Array = POOLS[chapter%POOLS.size()]
			var obstacle: int = HAWK if i in hawk_slots else (OVERHEAD if i in overhead_slots else pool[rng.randi_range(0,pool.size()-1)])
			if i in boards: obstacle = BOARD
			if i == hazard_slots[1] and section % 2 == 1: obstacle = PUDDLE
			# Never replace the first lesson or the last real dive with a feint.
			var feint := obstacle == HAWK and section == 1 and i == hawk_slots[0]
			# Coordinates, not the looping background, own credits. Rebuilding
			# a checkpoint never moves the two signs to a later obstacle.
			var plaque: String = SIGNATURES[section >> 1] if section in [0,2] and i==overhead_slots[0] else ""
			entries.append({"kind":"hazard","x":x,"obstacle":obstacle,"t":t,"feint":feint,"plaque":plaque})
			if not is_duck_kind(obstacle) and stamp_count<2:
				entries.append({"kind":"stamp","x":x+10.0,"y":169.0,"t":t})
				stamp_count+=1
	entries.sort_custom(func(a,b): return a.x<b.x)
	return {"entries":entries,"goals":goals}

static func endless_batch(start_x: float, rng: RandomNumberGenerator, obstacle_kind: int = -1, include_mail: bool = true, span: float = 720.0, include_stamp: bool = true) -> Array[Dictionary]:
	var obs := rng.randi_range(0,OBSTACLE_TYPES-1) if obstacle_kind<0 else clampi(obstacle_kind,0,OBSTACLE_TYPES-1)
	var x := start_x + span*rng.randf_range(0.57,0.65)
	var entries: Array[Dictionary] = [{"kind":"hazard","x":x,"obstacle":obs,"feint":obs==HAWK and rng.randf()<0.22}]
	if include_mail:
		entries.append({"kind":"mail","x":start_x+rng.randf_range(45,70),"y":220.0})
	if not is_duck_kind(obs) and include_stamp:
		entries.append({"kind":"stamp","x":x+10.0,"y":169.0})
	entries.sort_custom(func(a,b): return a.x<b.x)
	return entries
