extends SceneTree
const Layout := preload("res://scripts/core/route_layout.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var gd := root.get_node("GameData")
	for diff in 3:
		var duration: float=gd.CAMPAIGN_SECONDS
		assert(gd.campaign_speed_at(0,diff)==180.0)
		assert(gd.campaign_speed_at(duration,diff)==[270.0,300.0,330.0][diff])
		assert(absf(Layout.x_at_time(120.0,gd.campaign_length(diff))-(80.0+gd.campaign_length(diff)))<0.1)
		print("OK difficulty ",diff," 120 seconds; start 180; end ",gd.CAMPAIGN_FINAL_SPEEDS[diff])
	var minimum := INF
	var variation := 0
	for chapter in gd.LEVELS.size():
		var a: Dictionary = Layout.campaign(chapter,gd.LEVELS[chapter].length,125)
		var b: Dictionary = Layout.campaign(chapter,gd.LEVELS[chapter].length,126)
		assert(a.entries != b.entries)
		assert(a == Layout.campaign(chapter,gd.LEVELS[chapter].length,125))
		for seed in range(100,140):
			var route: Dictionary = Layout.campaign(chapter,gd.LEVELS[chapter].length,seed)
			assert(route.goals.size()==4)
			var credits: Array[String] = []
			for item in route.entries:
				if item.get("plaque","")!="":
					assert(item.obstacle==Layout.OVERHEAD)
					credits.append(item.plaque)
			assert(credits==["Gezzavi","Al29BUYO"])
			var left := Layout.START
			for j in 4:
				var mail := 0
				var overhead := 0
				var hawks := 0
				var hazards := 0
				for e in route.entries:
					if e.x < left or e.x >= route.goals[j]: continue
					if e.kind == "mail":
						mail += 1
						for h in route.entries:
							if h.kind != "hazard": continue
							minimum = minf(minimum, absf(e.x-h.x))
							assert(absf(e.x-h.x)>200.0)
					elif e.kind=="hazard":
						hazards+=1
						if e.obstacle==6: overhead+=1
						if e.obstacle==7: hawks+=1
				assert(mail==4 and overhead>=1 and hawks>=1 and hazards>=12 and hazards<=14)
				left = route.goals[j]
			variation += 1
		print("OK district ", chapter+1, " 40 seeds, 4 gates, 16 letters, 48–54 hazards")
	print("OK ",variation," seeds; minimum ground letter/hazard spacing ",minimum)
	var rng:=RandomNumberGenerator.new()
	rng.seed=2026
	var prior_x: float=-INF
	var min_hazard_gap:=INF
	for i in 500:
		var batch: Array = Layout.endless_batch(i*510.0,rng,i%9,i%3==0,510.0,true)
		for entry in batch:
			if entry.kind!="hazard": continue
			min_hazard_gap=minf(min_hazard_gap,entry.x-prior_x)
			prior_x=entry.x
			for p in batch:
				if p.kind=="mail": assert(absf(p.x-entry.x)>200.0)
	assert(min_hazard_gap>=450.0)
	print("OK 500 fastest endless batches; minimum hazard separation ",min_hazard_gap)
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(400)
	await process_frame
	quit()
