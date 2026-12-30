extends SceneTree
const Layout := preload("res://scripts/core/route_layout.gd")
var gd: Node
var game: Node
var failed := false
func _initialize() -> void: call_deferred("_run")
func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func check(ok: bool, title: String) -> void:
	if ok: print("OK: ",title)
	else:
		push_error(title)
		failed=true
func steer() -> void:
	var nearest:=INF
	var duck:=false
	for obs in get_nodes_in_group("obstacles"):
		var dx: float=obs.position.x-game.player.position.x
		if Layout.is_duck_kind(obs.kind) and dx>-52.0 and dx<125.0:
			duck=true
		elif not Layout.is_duck_kind(obs.kind) and dx>0.0:
			nearest=minf(nearest,dx)
	game.player.set_crouch(duck,"test")
	if not duck and game.player.is_on_floor() and nearest<game.speed*0.30:
		game.player.request_jump()
func dispatch(chapter: int,difficulty: int) -> void:
	gd.difficulty=difficulty
	gd.configure_run("story",chapter,true)
	gd.run_seed=16000+chapter*17+difficulty
	change_scene_to_file("res://scenes/main.tscn")
	await frames(4)
	game=current_scene
	check(absf(game.speed-180.0)<0.1,"district %d difficulty %d starts 180 px/s"%[chapter+1,difficulty])
	var mail_count:=0
	var hazard_count:=0
	var hawk_count:=0
	for entry in game._entries:
		if entry.kind=="mail": mail_count+=1
		elif entry.kind=="hazard":
			hazard_count+=1
			if entry.obstacle==Layout.HAWK: hawk_count+=1
	check(mail_count==16 and hazard_count>=60 and hazard_count<=68 and hawk_count>=4,"district %d: %d letters, %d hazards, %d hawks"%[chapter+1,mail_count,hazard_count,hawk_count])
	var initial_hearts: int=game.hearts
	var previous_speed: float=game.speed
	var last_gate:=0
	for n in 11500:
		if game.status=="dialogue":
			var t: float=game._campaign_elapsed
			await frames(12)
			check(absf(game._campaign_elapsed-t)<0.001,"dialogue does not advance active game time")
			game._skip_dialogue()
		if game.status=="result" or game.status=="failed": break
		if game.status=="running": steer()
		if game.speed+0.02<previous_speed:
			check(false,"speed regressed")
			break
		previous_speed=game.speed
		if game.delivered>last_gate:
			last_gate=game.delivered
			check(absf(game._campaign_elapsed-float(last_gate)*45.0)<0.10,"delivery %d at active %.3fs"%[last_gate,game._campaign_elapsed])
		await frames(1)
	check(game.status=="result" and game.delivered==4 and game.mail_collected==16,"district %d completes all deliveries and exact letters"%[chapter+1])
	check(absf(game._campaign_elapsed-180.0)<0.03 and absf(game.speed-gd.CAMPAIGN_FINAL_SPEEDS[difficulty])<0.1,"district %d exactly 180 active sec, final speed %.2f"%[chapter+1,game.speed])
	check(game.hearts<=initial_hearts and initial_hearts==[4,3,2][difficulty],"difficulty hearts never exceed starting count")
	game._stop_audio()
func _run() -> void:
	gd=root.get_node("GameData")
	# Existing menu entry is actually loaded before selecting a route.
	change_scene_to_file("res://scenes/main_menu.tscn")
	await frames(4)
	for chapter in gd.LEVELS.size():
		await dispatch(chapter,1)
		if failed:
			print("FAIL route state ",game.status," time ",game._campaign_elapsed," pos ",game.player.position.x)
			quit(1)
			return
	await dispatch(0,0)
	await dispatch(7,2)
	game._return_to_menu()
	await frames(8)
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(450)
	await frames(10)
	quit(1 if failed else 0)
