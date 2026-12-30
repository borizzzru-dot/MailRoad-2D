extends SceneTree
## Exercise the same scene and Weather node used by the game, without waiting
## many minutes for the normal endless mode's time schedule.
var failures := 0
var headless := DisplayServer.get_name() == "headless"
var output := "user://mailroad_weather_screens"
var env = preload("res://scripts/chapter_environment.gd")
func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		failures += 1
		push_error("FAIL "+message)

func screenshot(name: String) -> void:
	await process_frame
	if headless:
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame != null and not frame.is_empty(), name+" renders")
	if frame:
		frame.save_png(output.path_join(name+".png"))

func _run() -> void:
	root.size = Vector2i(960, 540)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var data := root.get_node("GameData")
	data.configure_run("endless",0,true)
	data.voice_volume = 0.0
	data.apply_audio()
	change_scene_to_file("res://scenes/main.tscn")
	for i in range(8):
		await process_frame
	var scene := current_scene
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.player.set_physics_process(false)
	var weather = scene.weather
	weather.set_process(false)
	var parallax := scene.get_node("ParallaxBackground")
	for district in [9, 10, 5, 6, 7]:
		env.apply_to(scene,district,false)
		var tex := parallax.get_node("NearLayer/Near").texture as Texture2D
		check(tex.resource_path.contains("/c%d/"%district) and tex.get_width()==1920,"biome %d texture is independent and full width"%district)
	env.apply_to(scene,9,false)
	weather.configure_endless(9,0,false)
	weather._update_endless(3.0)
	check(weather.weather_name=="Ясно" and weather.rain_strength==0.0 and weather.snow_strength==0.0,"clear rural weather")
	await screenshot("rural-clear")
	weather.configure_endless(9,1,false)
	weather._update_endless(3.0)
	check(weather.weather_name=="Облачно","cloudy weather label localized")
	var clear_sky: Color = weather.sky.modulate
	weather.configure_endless(9,2,false)
	check(is_equal_approx(weather.rain_strength,0.0) and weather.sky.modulate.is_equal_approx(clear_sky),"no abrupt weather flash")
	weather._update_endless(1.25)
	check(weather.rain_strength>0.1 and weather.rain_strength<0.9,"rain interpolates midway")
	var partial: float = weather.rain_strength
	weather.configure_endless(9,3,false)
	check(is_equal_approx(weather.rain_strength,partial),"interrupting a transition starts at current mix")
	weather._update_endless(3.0)
	check(weather.weather_name=="Снег" and is_equal_approx(weather.snow_strength,1.0) and is_zero_approx(weather.rain_strength),"snow replaces rain smoothly")
	await screenshot("rural-snow")
	env.apply_to(scene,10,false)
	weather.configure_endless(10,2,false)
	weather._update_endless(3.0)
	check(weather.weather_name=="Дождь" and is_equal_approx(weather.rain_strength,1.0) and weather.endless_district==10,"sea rain uses actual sea biome")
	await screenshot("sea-rain")
	var rain_pos: Vector2 = weather._drops[0]
	weather._process(0.2)
	check(not rain_pos.is_equal_approx(weather._drops[0]),"rain particles animate")
	weather.configure_endless(10,4,false)
	weather._update_endless(3.0)
	check(weather.weather_name=="Ветер" and is_equal_approx(weather.wind_strength,1.0),"wind mood and label")
	check(float(weather.clouds.get("scroll_speed"))>14.0,"wind speeds up moving clouds")
	var wind_pos: Vector2 = weather._wind[0]
	weather._process(0.2)
	check(not wind_pos.is_equal_approx(weather._wind[0]),"wind particles animate")
	await screenshot("sea-wind")
	weather.configure_endless(10,3,true)
	weather._update_endless(3.0)
	var snow_pos: Vector2 = weather._snow[0]
	weather._process(0.4)
	check(weather._snow[0].is_equal_approx(snow_pos) and is_zero_approx(float(weather.clouds.get("scroll_speed"))),"reduced motion freezes snow and clouds")
	weather.configure(3,false)
	check(not weather.endless_mode and is_zero_approx(weather.snow_strength) and weather.weather_name=="Вечер","campaign evening unchanged after endless")
	print("ENDLESS WEATHER CHECKS COMPLETE FAILURES: ", failures)
	# Release the looping music decoder before test-scene shutdown.
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit(1 if failures else 0)
