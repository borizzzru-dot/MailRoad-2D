extends SceneTree
var gd: Node
var game: Node
var failed := false
var obstacles_seen := {}
var regions_seen := {}
var moods_seen := {}
var weather_names := {}
var previous_speed := 0.0
var textures_seen := {}
var weather_strengths := {}
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, message: String) -> void:
	if ok: print("OK: ",message)
	else:
		failed=true
		push_error(message)
func wait_frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func _run() -> void:
	gd=root.get_node("GameData")
	gd.difficulty=1
	gd.configure_run("endless",0,true)
	gd.run_seed=32151
	gd.reduced_motion=false
	change_scene_to_file("res://scenes/main.tscn")
	await wait_frames(8)
	game=current_scene
	previous_speed=game.speed
	for frame in 21500: # Over 5.9 in-game minutes, all ten districts.
		if game.status!="running": break
		if frame==3000:
			var elapsed: float=game._endless_time
			game._pause_run()
			await wait_frames(30)
			check(absf(game._endless_time-elapsed)<0.001 and paused,"pause freezes biome, weather and speed clock")
			game._resume_run()
		var nearest := INF
		var duck := false
		for obs in get_nodes_in_group("obstacles"):
			var dx: float = obs.position.x-game.player.position.x
			obstacles_seen[obs.kind]=true
			if obs.kind in [6,7] and dx > -44.0 and dx < 110.0: duck=true
			elif obs.kind not in [6,7] and dx>0: nearest=minf(nearest,dx)
		game.player.set_crouch(duck,"test")
		if not duck and game.player.is_on_floor() and nearest < game.speed*0.30:
			game.player.request_jump()
		regions_seen[game._endless_region % game.ENDLESS_REGIONS.size()]=true
		moods_seen[game._endless_weather_step % game.ENDLESS_WEATHER.size()]=true
		weather_names[game.weather.weather_name]=true
		var texture: Texture2D = game.get_node("ParallaxBackground/NearLayer/Near").texture
		if texture!=null: textures_seen[texture.resource_path]=true
		if game.weather.has_method("configure_endless"):
			if game.weather.rain_strength>0.8: weather_strengths["rain"]=true
			if game.weather.snow_strength>0.8: weather_strengths["snow"]=true
			if game.weather.wind_strength>0.8: weather_strengths["wind"]=true
		if frame%2280==0:
			print("zone ",game._endless_region+1, " speed=",game.speed," points=",game.score," hearts=",game.hearts," letters=",game.mail_collected)
		if game.speed+0.01<previous_speed:
			check(false,"speed decreased during active endless run")
			break
		previous_speed=game.speed
		await wait_frames(1)
	check(game.status=="running" and game.player.position.x+game._endless_world_offset>80000,"actual uninterrupted long physics run")
	check(regions_seen.size()==10,"all ten regions including countryside, mountain and coast")
	check(moods_seen.size()==5,"all five weather moods scheduled")
	check(textures_seen.size()==10,"all ten actual district textures loaded")
	check(game._endless_signs==2,"only two developer plaques during the entire endless run")
	check(obstacles_seen.size()==9,"all nine hazard types spawned")
	check(game.speed>800.0 and absf(game.speed-(175.0+2.1*game._endless_time))<0.01,"uncapped progression reaches >800 px/s, exactly double v16 ramp")
	check(game.mail_collected>0 and game.mail_collected<=ceili(game._endless_batch_index/2.0),"rare letters spaced at least two batches")
	check(game.delivered>0 and game.score>0,"endless delivers and scores")
	check(game.safe_ducks>0,"real overhead crouches passed")
	if game.weather.has_method("configure_endless"):
		check(weather_names.has("Снег") and weather_names.has("Ветер") and weather_names.has("Дождь"),"observed actual rain, snow and wind weather labels")
		check(weather_strengths.size()==3,"rain, snow and wind transitioned to actual full visual strength")
	var record: int=game.score
	game._return_to_menu()
	await wait_frames(8)
	gd.load_save()
	check(gd.endless_best>=record,"endless record saved at exit")
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(450)
	await wait_frames(10)
	quit(1 if failed else 0)
