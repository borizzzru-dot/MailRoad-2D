extends SceneTree
var failures := 0
var headless := DisplayServer.get_name() == "headless"
var output := "user://mailroad_city_screens"
var env = preload("res://scripts/chapter_environment.gd")
func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, msg: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL "+msg)
	else:
		print("PASS "+msg)

func picture(name: String) -> void:
	for i in 4:
		await process_frame
		if not headless:
			await RenderingServer.frame_post_draw
	if headless:
		return
	var im := root.get_texture().get_image()
	check(im != null and not im.is_empty(), name+" renders")
	if im:
		im.save_png(output.path_join(name+".png"))

func _run() -> void:
	root.size = Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var data := root.get_node("GameData")
	data.voice_volume = 0.0
	data.apply_audio()
	data.configure_run("story", 0, true)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 8:
		await process_frame
		if not headless:
			await RenderingServer.frame_post_draw
	var level := current_scene
	level.player.set_physics_process(false)
	level.set_physics_process(false)
	level.set_process(false)
	var parallax := level.get_node("ParallaxBackground")
	var camera: Camera2D = level.get_node("Camera2D")
	for district in [1,2,3,4,5,6,7,8,11,12]:
		env.apply_to(level,district,false)
		level.weather.configure(district-3 if district>10 else district-1,false)
		check(int(level.weather.chapter)==(district-3 if district>10 else district-1),"weather district %d"%district)
		var near := parallax.get_node("NearLayer/Near") as Sprite2D
		var hills := parallax.get_node("HillsLayer/Hills") as Sprite2D
		check(near.texture.get_width()==1920 and near.region_rect.size.x==1920 and near.get_parent().motion_mirroring.x==1920,"district %d full width near"%district)
		check(hills.texture.get_width()==1440 and hills.get_parent().motion_mirroring.x==1440,"district %d full width skyline"%district)
		camera.position.x=240.0
		camera.force_update_scroll()
		await picture("district%d-start"%district)
		camera.position.x=2240.0
		camera.force_update_scroll()
		await picture("district%d-advanced"%district)
	env.apply_to(level,8,true)
	for i in 2:
		await process_frame
	check(level.get_node("WeatherCanvas").get_node_or_null("DistrictDecor")==null,"reduced motion removes ambient decoration")
	level.weather.configure(7,true)
	check(level.weather.weather_name=="Вечер","festival dusk mood")
	level.weather.configure(6,false)
	check(level.weather.weather_name=="Дождь","port rain mood")
	print("CITY VISUAL CHECKS COMPLETE FAILURES: ",failures)
	# Release the looping music decoder before test-scene shutdown.
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit(1 if failures else 0)
