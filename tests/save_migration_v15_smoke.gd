extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	# This test intentionally creates a v14 save fixture. Only run with isolated XDG data home.
	var cfg := ConfigFile.new()
	cfg.set_value("game","best",987)
	cfg.set_value("story","unlocked",3)
	for i in 4:
		cfg.set_value("story","score_%d"%i,100+i)
		cfg.set_value("story","medal_%d"%i,3)
	cfg.set_value("settings","difficulty",2)
	cfg.set_value("settings","effects",0.35)
	cfg.set_value("settings","voice",0.6)
	cfg.set_value("settings","reduced_motion",true)
	cfg.set_value("settings","subtitles",false)
	cfg.set_value("legacy","user_key","retain_me")
	assert(cfg.save("user://save.cfg")==OK)
	var gd := root.get_node("GameData")
	gd.load_save()
	assert(gd.unlocked==4 and gd.records == [100,101,102,103,0,0,0,0,0,0] and gd.medals == [3,3,3,3,0,0,0,0,0,0])
	assert(gd.endless_best==987 and gd.total_deliveries==12 and gd.xp==600)
	assert(gd.difficulty==2 and absf(gd.effects_volume-0.35)<0.001 and absf(gd.voice_volume-0.6)<0.001 and gd.reduced_motion and not gd.subtitles)
	assert(gd.save_progress())
	assert(cfg.load("user://save.cfg")==OK and cfg.get_value("legacy","user_key")=="retain_me")
	print("PASS v14 save retained; 5th district unlocked, records/settings and unknown keys preserved")
	# Release the looping music decoder before test-scene shutdown.
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit()
