extends SceneTree
## Run with: godot --headless -s res://tests/daylight_v18_smoke.gd
## With a display, also saves four captures under user://.
const District := preload("res://scripts/chapter_environment.gd")
const Route := preload("res://scripts/core/route_layout.gd")
var failures := 0

func check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var data := root.get_node("GameData")
	root.size = Vector2i(960,540)
	data.configure_run("story",0,true)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 8:
		await process_frame
	var game := current_scene
	game.player.set_physics_process(false)
	game.set_physics_process(false)
	game.set_process(false)
	var bg := game.get_node("ParallaxBackground")
	var daylight := bg.get_node("SkyLayer/Daylight")
	var walk := bg.get_node("LanternLayer/LanternWalk")
	var street := bg.get_node("NearLayer/Near")
	var weather = game.weather
	check(bg.get_node("HillsLayer").motion_scale.x < street.get_parent().motion_scale.x and street.get_parent().motion_scale.x < walk.get_parent().motion_scale.x,"Depth order")
	check(fposmod(game.ENDLESS_REBASE_STRIDE*walk.get_parent().motion_scale.x,walk.get_parent().motion_mirroring.x)==0,"Rebase seam")
	for district in range(1,13):
		District.apply_to(game,district,false)
		check(bg.get_node("SkyLayer/Daylight")==daylight and bg.get_node("LanternLayer/LanternWalk")==walk,"One light rig across districts")
		var index := 0
		for seconds in [0,40,79,110]:
			game._campaign_elapsed = Route.CAMPAIGN_SECONDS*seconds/120.0
			# After a capture, process_frame fires before Daylight._process.
			# Cross a complete update before inspecting the new clock.
			await process_frame
			await process_frame
			check(daylight.period_name == ["Утро","День","Вечер","Ночь"][index],"District %d time %d" % [district,seconds])
			if index==1:
				check(street.self_modulate==Color.WHITE and walk.glow==0,"Unfiltered midday")
			if index==3:
				check(street.self_modulate.r<street.self_modulate.b and walk.glow==1.0,"Light lamps at night")
			if district==1 and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("user://daylight_%d.png"%seconds)
			index += 1
	game._endless = true
	game._endless_time = 143.95
	await process_frame
	var before: Color = daylight.top
	game._endless_time = 144.0
	await process_frame
	check(absf(daylight.top.r-before.r)<0.005 and daylight.period_name=="Утро","Continuous rollover")
	District.apply_to(game,3,true)
	weather.configure_endless(3,2,true)
	game._endless_time = 110.0
	await process_frame
	check(daylight.still and daylight.night==1.0 and weather.label.text=="Дождь","Reduced motion, independent rain at night")
	print("DAYLIGHT V18 FAILURES: ", failures)
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit(1 if failures else 0)
