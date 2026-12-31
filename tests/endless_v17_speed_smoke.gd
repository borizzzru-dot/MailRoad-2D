extends SceneTree
const Sweep := preload("res://scripts/core/endless_sweep.gd")
var gd: Node
var game: Node
var failed := false
func _initialize() -> void: call_deferred("_run")
func check(ok: bool,message: String) -> void:
	if ok: print("OK: ",message)
	else:
		failed=true
		push_error(message)
func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func launch(difficulty: int) -> void:
	gd.difficulty=difficulty
	gd.configure_run("endless",0,true)
	gd.run_seed=73431
	change_scene_to_file("res://scenes/main.tscn")
	await frames(8)
	game=current_scene
	for child in game.objects.get_children():
		game.objects.remove_child(child)
		child.queue_free()
	# Block random batches for deliberately isolated high-speed encounters.
	game._next_batch=1.0e9
func high_speed() -> void:
	game._endless_time=10000.0
	game._endless_next_region_time=10038.0
	game._endless_next_weather_time=10019.0
func _run() -> void:
	gd=root.get_node("GameData")
	gd.voice_volume=0
	gd.apply_audio()
	var box:=Rect2(100,100,10,20)
	check(is_equal_approx(Sweep.contact_time(Vector2(0,110),Vector2(200,110),box,Vector2(10,18)),0.45),"swept contact crosses a narrow collider in a single tick")
	check(Sweep.contact_time(Vector2(0,139),Vector2(200,139),box,Vector2(10,18))==INF,"vertical miss remains a miss")
	check(Sweep.contact_time(Vector2(0,0),Vector2(200,110),box,Vector2(10,18))==INF,"diagonal movement avoids false union-box collision")
	for difficulty in 3:
		await launch(difficulty)
		var multiplier: float=[0.85,1.0,1.12][difficulty]
		check(absf(game.endless_speed_at(0)-175.0*multiplier)<0.001,"difficulty %d: initial speed preserved"%difficulty)
		check(absf((game.endless_speed_at(60)-game.endless_speed_at(0))-126.0*multiplier)<0.001,"difficulty %d: exact doubled slope"%difficulty)
		check(game.endless_speed_at(3600)>game.endless_speed_at(1800) and game.endless_speed_at(1800)>320*multiplier,"difficulty %d: no upper speed ceiling"%difficulty)
		check(is_equal_approx(game.endless_batch_span(320.0*multiplier),425.0) and game.endless_batch_span(1500.0)>=1500.0*425.0/(320.0*multiplier),"difficulty %d: high speed preserves safe timing with 20%% more encounters"%difficulty)
		game._stop_audio()
	await launch(1)
	var px: float=game.player.position.x
	var letters: int=game.mail_collected
	var health: int=game.hearts
	game._spawn_entry({"kind":"mail","x":px+75.0,"y":220.0})
	game._spawn_entry({"kind":"hazard","x":px+180.0,"obstacle":0})
	high_speed()
	await frames(1)
	check(game.speed>21000.0 and game.player.position.x-px>300.0,"real physics moves more than 300 px in one step")
	check(game.mail_collected==letters+1 and game.hearts==health-1,"envelope and hazard both register when completely crossed in one tick")
	await frames(3)
	check(game.mail_collected==letters+1 and game.hearts==health-1,"no repeated damage or duplicate collection")
	check(game.player.is_on_floor() and absf(game.player.position.y-222.0)<2.0,"moving ground remains under runner at extreme speed")
	game._stop_audio()
	await launch(1)
	game.player.set_crouch(true,"test")
	await frames(3)
	check(game.player.crouching,"crouch input active before fast hawk approach")
	px=game.player.position.x
	health=game.hearts
	game._spawn_entry({"kind":"hazard","x":px+180.0,"obstacle":7})
	high_speed()
	await frames(2)
	check(game.hearts==health and game.safe_ducks==1,"high-speed hawk is avoided by crouching")
	game.player.set_crouch(false,"test")
	await frames(2)
	check(not game.player.crouching,"release still restores standing")
	game.player.request_jump()
	await frames(4)
	check(not game.player.is_on_floor() and game.player.position.y<213.0,"jump still responds after high speed crouch")
	game._stop_audio()
	await launch(1)
	px=game.player.position.x
	game._spawn_entry({"kind":"hazard","x":px+400.0,"obstacle":3})
	var obs: Node=game.objects.get_child(0)
	var shift:=240000.0
	game.player.position.x+=shift
	game.ground_body.position.x+=shift
	game.camera.position.x+=shift
	game._next_batch+=shift
	obs.position.x+=shift
	var prior_x: float=game.player.position.x
	game._rebase_endless_world()
	check(game._endless_world_offset==192000.0 and absf(game.player.position.x+game._endless_world_offset-prior_x)<0.1,"long-run floating origin preserves distance")
	check(absf(obs.position.x-game.player.position.x-400.0)<0.1,"floating origin preserves obstacle relative position")
	game._stop_audio()
	game._return_to_menu()
	await frames(8)
	var music:=root.get_node_or_null("MusicManager")
	if music!=null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(300)
	quit(1 if failed else 0)
