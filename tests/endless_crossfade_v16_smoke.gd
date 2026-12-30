extends SceneTree
## Actual scene tests, optionally with framebuffer evidence under a display.
## Capture old, start, quarter, half, three-quarter and finished crossfade.
var failures := 0
var env = preload("res://scripts/chapter_environment.gd")
var headless := DisplayServer.get_name() == "headless"
var output := "user://mailroad_crossfade_screens"
func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ",message)
	else:
		failures += 1
		push_error("FAIL "+message)

func shot(name: String) -> Image:
	for i in range(3):
		await process_frame
		if not headless:
			await RenderingServer.frame_post_draw
	if headless:
		return null
	var frame := root.get_texture().get_image()
	check(frame != null and not frame.is_empty(),name+" rendered")
	if frame != null and not frame.is_empty():
		frame.save_png(output.path_join(name+".png"))
	return frame

func distance(a: Image,b: Image) -> float:
	if a == null or b == null:
		return 1.0
	var total := 0.0
	var n := 0
	var w := mini(a.get_width(),b.get_width())
	var h := mini(a.get_height(),b.get_height())
	# Central landscape excluding HUD / bottom touch controls.
	for y in range(roundi(h*0.22),roundi(h*0.87),4):
		for x in range(roundi(w*0.04),roundi(w*0.96),4):
			var p := a.get_pixel(x,y)
			var q := b.get_pixel(x,y)
			total += (absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b))/3.0
			n += 1
	return total/maxf(1.0,n)

func _run() -> void:
	root.size = Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var data := root.get_node("GameData")
	data.voice_volume = 0.0
	data.apply_audio()
	data.reduced_motion = true
	data.configure_run("endless",0,true)
	change_scene_to_file("res://scenes/main.tscn")
	for i in range(10):
		await process_frame
	var scene := current_scene
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.player.set_physics_process(false)
	var weather = scene.weather
	weather.set_process(false)
	var backdrop := scene.get_node("ParallaxBackground")
	var sky := backdrop.get_node("SkyLayer/Sky") as Sprite2D
	var near := backdrop.get_node("NearLayer/Near") as Sprite2D
	var cloud := backdrop.get_node("CloudsLayer/Clouds") as Sprite2D
	var canvas := scene.get_node("WeatherCanvas")

	# Freeze a real scene's camera/particles and preserve its cloud crop.
	env.apply_to(scene,1,true)
	weather.configure_endless(1,0,true)
	weather._update_endless(3.0)
	var cloud_rect := cloud.region_rect
	cloud_rect.position.x = 317.0
	cloud.region_rect = cloud_rect
	var original_sky := sky.texture
	var original_near_mirror: Vector2 = near.get_parent().motion_mirroring
	var before := await shot("01-old-city")
	env.transition_to(scene,8,true,2.8)
	var state := scene.get_node("DistrictTransition")
	state.set_process(false)
	check(env.is_transitioning(scene),"terrain transition started")
	check(is_zero_approx(env.transition_progress(scene)),"terrain starts exactly at old sample")
	check(state.entries.size()==8,"one shader for each of eight parallax layers")
	check(sky.texture.resource_path.contains("/c8/"),"incoming sky assigned immediately")
	var sky_material := sky.material as ShaderMaterial
	check(sky_material!=null and sky_material.get_shader_parameter("departing_texture")==original_sky,"outgoing sky texture retained in shader")
	check(cloud.region_rect==cloud_rect,"cloud UV phase stays continuous")
	check(near.get_parent().motion_mirroring==original_near_mirror,"parallax width unchanged")
	var start := await shot("02-start")
	state._process(0.7)
	check(env.transition_progress(scene)>0.0 and env.transition_progress(scene)<0.3,"terrain quarter progress eased")
	var quarter := await shot("03-quarter")
	state._process(0.7)
	check(is_equal_approx(env.transition_progress(scene),0.5),"terrain halfway samples old and new")
	check(is_equal_approx(float(sky_material.get_shader_parameter("transition_progress")),0.5),"GPU blend progress updates with scene")
	var halfway := await shot("04-half")
	state._process(0.7)
	check(env.transition_progress(scene)>0.7 and env.transition_progress(scene)<1.0,"terrain three-quarter progress eased")
	var late := await shot("05-three-quarter")
	state._process(0.699)
	var almost := await shot("06-almost-finished")
	state._process(0.01)
	check(not env.is_transitioning(scene) and state.entries.is_empty(),"completed fade releases temporary shader references")
	check(sky.material==null and near.material==null,"restored normal scene materials")
	var after := await shot("07-new-festival")
	if not headless:
		var delta_all := distance(before,after)
		var delta_start := distance(before,start)
		var delta_mid_a := distance(before,halfway)
		var delta_mid_b := distance(halfway,after)
		var delta_end := distance(almost,after)
		print("PAGE PIXEL DISTANCES total=",delta_all," start=",delta_start," mid_old=",delta_mid_a," mid_new=",delta_mid_b," final=",delta_end)
		check(delta_all>0.065,"real old and new rendered landscapes differ")
		check(delta_start<0.025,"no initial screen flash or abrupt swap")
		check(delta_mid_a>0.02 and delta_mid_b>0.02,"real midpoint contains neither endpoint alone")
		check(distance(before,quarter)<delta_mid_a and distance(before,late)>delta_mid_a,"real landscape progresses monotonically")
		check(delta_end<0.02,"no flash when shader resources are released")

	# Decorations and request coalescing use a separate blend channel; no
	# more than two decor nodes or eight temporary materials can exist.
	env.apply_to(scene,8,false)
	env.transition_to(scene,9,false,2.8)
	state.set_process(false)
	var outgoing := canvas.get_node_or_null("DistrictDecorOutgoing") as Node2D
	var incoming := canvas.get_node_or_null("DistrictDecor") as Node2D
	check(outgoing!=null and incoming!=null and is_zero_approx(incoming.self_modulate.a),"decor begins old-visible and new-transparent")
	state._process(1.4)
	check(is_equal_approx(outgoing.self_modulate.a,0.5) and is_equal_approx(incoming.self_modulate.a,0.5),"decor crossfades independently of weather")
	env.transition_to(scene,10,false,2.8)
	check(state.pending.size()==3 and state.entries.size()==8,"interrupt request coalesced without third texture set")
	check(near.texture.resource_path.contains("/c9/"),"queued request does not cut active blend")
	state._process(1.5)
	state.set_process(false)
	check(env.is_transitioning(scene) and near.texture.resource_path.contains("/c10/"),"queued region begins after current completes")
	# Pause mode enforced even though parent Main uses PROCESS_MODE_ALWAYS.
	state.set_process(true)
	var pause_progress := env.transition_progress(scene)
	paused = true
	await create_timer(0.12, true).timeout
	check(is_equal_approx(env.transition_progress(scene),pause_progress),"terrain fade freezes while paused")
	paused = false
	state.set_process(false)
	state._process(3.0)
	check(not env.is_transitioning(scene) and canvas.get_node_or_null("DistrictDecorOutgoing")==null,"outgoing particles removed after final blend")

	# Weather now blends district tint/speed along with particle strength.
	weather.configure_endless(1,0,false)
	weather._update_endless(3.0)
	var tint_before: Color = weather.sky.modulate
	var cloud_before: float = float(weather.clouds.get("scroll_speed"))
	weather.configure_endless(8,3,false)
	check(weather.sky.modulate.is_equal_approx(tint_before) and is_equal_approx(float(weather.clouds.get("scroll_speed")),cloud_before),"no dusk or wind snap on weather change")
	check(weather.weather_name=="Ясно" and is_zero_approx(weather.snow_strength),"old label and particles remain at start")
	weather._update_endless(1.4)
	check(weather.snow_strength>0.1 and weather.snow_strength<0.9,"snow gradually grows through midpoint")
	check(weather._night_current>0.1 and weather._night_current<0.9,"dusk tint is also interpolated")
	var phase: float = weather._blend_elapsed
	weather.configure_endless(8,3,false)
	check(is_equal_approx(weather._blend_elapsed,phase),"same scheduler request does not restart blend")
	weather._update_endless(3.0)
	check(weather.weather_name=="Снег" and is_equal_approx(weather.snow_strength,1.0),"snow settles and localized label updates")
	var coastal_before: float = float(weather.clouds.get("scroll_speed"))
	weather.configure_endless(10,4,false)
	check(is_equal_approx(float(weather.clouds.get("scroll_speed")),coastal_before),"coastal cloud speed starts at previous value")
	weather._update_endless(1.4)
	check(weather.wind_strength>0.1 and weather.wind_strength<0.9,"wind blends in gradually")
	weather._update_endless(3.0)
	check(weather.weather_name=="Ветер" and is_equal_approx(weather._district_wind_current,1.5),"coastal wind settles at target")
	await shot("08-weather-wind")
	print("ENDLESS CROSSFADE V16 FAILURES ",failures)
	# Release the looping music decoder before test-scene shutdown.
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit(1 if failures else 0)
