extends RefCounted
## Four temporal districts of exactly 45 seconds; distances increase as the
## character accelerates. Four safe letters per delivery, three required.
const SEGMENTS := 4
const REQUIRED := 3
const START := 80.0
const OVERHEAD := 6
const HAWK := 7
const OBSTACLE_TYPES := 8
const CAMPAIGN_SECONDS := 180.0
const BASE_SPEED := 180.0
const POOLS := [[0,1,2,3],[1,3,4,2],[4,5,3],[0,1,3,5],[0,2,3,5],[1,3,4,5],[0,3,4,5],[0,1,2,5],[0,2,3,4,5],[1,2,3,4,5]]

static func is_duck_kind(kind: int) -> bool:
	return kind == OVERHEAD or kind == HAWK

static func x_at_time(t: float, length: float) -> float:
	# Integral of linearly increasing velocity. length specifies the
	# difficulty's final distance and allows exactly 180 active seconds.
	var t0 := clampf(t,0.0,CAMPAIGN_SECONDS)
	return START + BASE_SPEED*t0 + (length-BASE_SPEED*CAMPAIGN_SECONDS)*pow(t0/CAMPAIGN_SECONDS,2.0)

static func campaign(chapter: int, length: float, seed_value: int = 0) -> Dictionary:
	var entries: Array[Dictionary] = []
	var goals: Array[float] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec()) ^ randi()
	# 60–68 hazards vs v15's 32, varying by district; exactly 16 letters.
	# Slot centers are spaced by >=2.1s at any speed, sufficient for a
	# full 0.7s jump/landing and a visible hawk telegraph.
	var slots := 19 + (chapter % 3)
	var section_time := CAMPAIGN_SECONDS/SEGMENTS
	var step := section_time/slots
	for section in SEGMENTS:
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
		if chapter>=4: hawk_slots.append(hazard_slots[-5])
		var stamp_count:=0
		for i in hazard_slots:
			var t:=t0+step*(i+0.5)+rng.randf_range(-step*0.06,step*0.06)
			var x:=x_at_time(t,length)
			var pool: Array = POOLS[chapter%POOLS.size()]
			var obstacle: int = HAWK if i in hawk_slots else (OVERHEAD if i in overhead_slots else pool[rng.randi_range(0,pool.size()-1)])
			entries.append({"kind":"hazard","x":x,"obstacle":obstacle,"t":t})
			if not is_duck_kind(obstacle) and stamp_count<2:
				entries.append({"kind":"stamp","x":x+10.0,"y":169.0,"t":t})
				stamp_count+=1
	entries.sort_custom(func(a,b): return a.x<b.x)
	return {"entries":entries,"goals":goals}

static func endless_batch(start_x: float, rng: RandomNumberGenerator, obstacle_kind: int = -1, include_mail: bool = true, span: float = 720.0, include_stamp: bool = true) -> Array[Dictionary]:
	var obs := rng.randi_range(0,OBSTACLE_TYPES-1) if obstacle_kind<0 else clampi(obstacle_kind,0,OBSTACLE_TYPES-1)
	var x := start_x + span*rng.randf_range(0.57,0.65)
	var entries: Array[Dictionary] = [{"kind":"hazard","x":x,"obstacle":obs}]
	if include_mail:
		entries.append({"kind":"mail","x":start_x+rng.randf_range(45,70),"y":220.0})
	if not is_duck_kind(obs) and include_stamp:
		entries.append({"kind":"stamp","x":x+10.0,"y":169.0})
	entries.sort_custom(func(a,b): return a.x<b.x)
	return entries
