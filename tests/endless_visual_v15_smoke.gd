extends SceneTree
var failed := false
var output := "user://mailroad_endless_screens"
var level: Node
func _initialize() -> void: call_deferred("_run")
func frames(n: int) -> void:
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw
func screenshot(name: String) -> void:
	await frames(3)
	var im := root.get_texture().get_image()
	if im==null or im.is_empty():
		failed=true
		push_error("No rendered frame "+name)
	else:
		im.save_png(output.path_join(name+".png"))
		print("OK screenshot ",name)
func touch(point: Vector2,hold: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index=0
	ev.position=point*Vector2(root.size)/Vector2(480,270)
	ev.pressed=hold
	Input.parse_input_event(ev)
	await frames(3)
func _run() -> void:
	var gd:=root.get_node("GameData")
	gd.configure_run("endless",0,true)
	gd.reduced_motion=false
	gd.voice_volume=0
	gd.apply_audio()
	root.size=Vector2i(960,540)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	change_scene_to_file("res://scenes/main.tscn")
	await frames(8)
	level=current_scene
	# Keep scene real, advance its scheduler through biome/mood transitions;
	# physical long-run coverage is separate endless_v15_smoke.gd.
	await touch(Vector2(28,252),true)
	await frames(8)
	if not level.player.crouching: failed=true
	await screenshot("00-crouch-clear")
	await touch(Vector2(28,252),false)
	# After checking touch and avatar, stop player progression but not scenery
	# animation in this strictly test-only capture to avoid collisions.
	level.player.process_mode=Node.PROCESS_MODE_DISABLED
	level._endless_zone_banner.visible=false
	for district_index in 10:
		if district_index>0:
			level._endless_next_region_time=level._endless_time+0.01
			# Transition is actually rendered over 0.9 seconds.
			await create_timer(3.2).timeout
		if district_index==1 or district_index==2 or district_index==3 or district_index==4:
			level._endless_next_weather_time=level._endless_time+0.01
			await create_timer(2.8).timeout
		var texture: Texture2D = level.get_node("ParallaxBackground/NearLayer/Near").texture
		var expected_id: int = level.ENDLESS_REGIONS[district_index]
		if not ("c%d/"%expected_id) in texture.resource_path:
			push_error("Incorrect district texture "+texture.resource_path)
			failed=true
		await screenshot("district-%02d-mood-%d"%[expected_id,level.weather.endless_mood])
	level._stop_audio()
	level._return_to_menu()
	await frames(8)
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(300)
	quit(1 if failed else 0)
