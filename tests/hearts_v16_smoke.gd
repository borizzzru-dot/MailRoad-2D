extends SceneTree
var failed:=false
var gd: Node
var game: Node
func _initialize() -> void: call_deferred("_run")
func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func check(ok: bool,title: String) -> void:
	if ok: print("OK: ",title)
	else:
		failed=true
		push_error(title)
func _run() -> void:
	gd=root.get_node("GameData")
	var cfg:=ConfigFile.new()
	cfg.set_value("story","unlocked",3)
	cfg.set_value("progress","xp",4000)
	cfg.set_value("checkpoint","schema",15)
	cfg.set_value("checkpoint","state",{"route":2,"difficulty":1,"seed":1616,"x":13200.0,"delivered":2,"hearts":5,"score":109,"bag":1,"stamps":3,"hits":1,"letters":7,"ducks":2})
	check(cfg.save("user://save.cfg")==OK,"v15 checkpoint fixture")
	gd.load_save()
	check(gd.can_resume(2) and gd.route_checkpoint.elapsed==90.0 and absf(gd.route_checkpoint.x-(80.0+gd.campaign_distance_at(90.0,1)))<0.1 and gd.route_checkpoint.score==109,"v15 checkpoint remapped preserving seed, reward and two completed addresses")
	check(gd.route_checkpoint.hearts==3,"old rank bonus capped to difficulty")
	gd.configure_run("story",2,false,true)
	change_scene_to_file("res://scenes/main.tscn")
	await frames(5)
	game=current_scene
	check(game.delivered==2 and game.hearts==3 and game.speed>235.0 and game.speed<245.0,"resumed 90s checkpoint at correct ramp speed")
	game._invulnerability=0
	game._on_obstacle_hit(game.player)
	check(game.hearts==2 and gd.route_checkpoint.hearts==2,"damage persisted immediately after checkpoint")
	game._return_to_menu()
	await frames(5)
	gd.load_save()
	check(gd.route_checkpoint.hearts==2,"leaving game does not regenerate hearts")
	gd.configure_run("story",2,false,true)
	change_scene_to_file("res://scenes/main.tscn")
	await frames(5)
	game=current_scene
	check(game.hearts==2,"reopening preserves remaining hearts")
	game.player.position.x=game._goals[2]
	game._campaign_elapsed=135.0
	game.bag=3
	game._check_gate()
	check(game.hearts==2 and game.delivered==3,"successful delivery does not refill hearts")
	if game.status=="dialogue": game._skip_dialogue()
	game.player.position.x=game._goals[3]
	game._campaign_elapsed=180.0
	game.bag=0
	game._check_gate()
	check(game.status=="failed","missing letters offers retry")
	game._restore_checkpoint()
	check(game.hearts==2 and game.delivered==3,"checkpoint retry cannot refill hearts")
	game._invulnerability=0
	game._on_obstacle_hit(game.player)
	game._invulnerability=0
	game._on_obstacle_hit(game.player)
	check(game.hearts==0 and game.status=="failed" and not gd.can_resume(2),"zero hearts requires new full route")
	game._restart()
	await frames(5)
	game=current_scene
	check(game.hearts==3 and game.delivered==0,"full restart alone grants new difficulty hearts")
	for diff in 3:
		gd.route_difficulty=diff
		check(gd.max_health()==[4,3,2][diff],"difficulty %d grants fixed hearts regardless of high rank"%diff)
	game._stop_audio()
	game._return_to_menu()
	await frames(8)
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(450)
	await frames(10)
	quit(1 if failed else 0)
