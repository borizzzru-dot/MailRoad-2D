extends SceneTree
## Coverage for the exact packaged assets and route reproducibility, with isolated save.
var failed := false
var passes := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: " + message)
	else:
		passes += 1
func _run() -> void:
	var gd := root.get_node("GameData")
	var layout := load("res://scripts/core/route_layout.gd")
	check(gd.LEVELS.size() == 10, "ten distinct story routes")
	var names: Dictionary = {}
	var total_duration := 0.0
	for i in gd.LEVELS.size():
		var level: Dictionary = gd.LEVELS[i]
		var duration: float = gd.CAMPAIGN_SECONDS
		total_duration += duration
		check(duration == 180.0 and float(level.speed)==180.0 and is_equal_approx(float(level.length),gd.campaign_length(1)), "route %d: exact initial speed and 180-second active distance" % (i+1))
		check(not names.has(level.district), "district name unique")
		names[level.district] = true
		var a: Dictionary = layout.campaign(i, float(level.length), 1015)
		var b: Dictionary = layout.campaign(i, float(level.length), 1016)
		var repeat: Dictionary = layout.campaign(i, float(level.length), 1015)
		check(a == repeat, "same seed reproduces checkpoint route")
		check(a.entries != b.entries, "route layout changes across seeds")
		var mail_a: Array = []
		var mail_b: Array = []
		for entry in a.entries:
			if entry.kind == "mail": mail_a.append(entry.x)
		for entry in b.entries:
			if entry.kind == "mail": mail_b.append(entry.x)
		check(mail_a != mail_b and mail_a.size()==16 and mail_b.size()==16, "exact 16 letters and varied positions across seeds")
		var last := 80.0
		for goal in a.goals:
			var count := 0
			var hazards := 0
			for entry in a.entries:
				if entry.x > last and entry.x < goal:
					if entry.kind == "mail": count += 1
					if entry.kind == "hazard": hazards += 1
			check(count >= layout.REQUIRED, "enough letters between checkpoints")
			check(hazards > 0, "obstacles between checkpoints")
			last = goal
		for j in gd.DIALOGUES[i].size():
			var name := "res://assets/voices/c%d_%02d.ogg" % [i+1,j+1]
			var stream := load(name) as AudioStream if ResourceLoader.exists(name) else null
			check(stream != null and stream.get_length() > 0.75, "voice stream loaded: " + name)
		for name in ["sky","sun","high_clouds","clouds","storm_clouds","hills","near","ground"]:
			var path := "res://assets/districts/c%d/%s.png" % [gd.scenery_id(i),name]
			var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
			check(texture != null and texture.get_width() > 0 and texture.get_height() > 0, "district texture: " + path)
	for district in [9, 10]:
		for name in ["sky","sun","high_clouds","clouds","storm_clouds","hills","near","ground"]:
			var path := "res://assets/districts/c%d/%s.png" % [district,name]
			var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
			check(texture != null and texture.get_width() > 0 and texture.get_height() > 0, "endless-only district texture: " + path)
	print("ASSET/ROUTE CHECKS ", passes, " theoretical campaign duration ",snappedf(total_duration/60.0,0.1)," min")
	# Release the looping music decoder before test-scene shutdown.
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit(1 if failed else 0)
