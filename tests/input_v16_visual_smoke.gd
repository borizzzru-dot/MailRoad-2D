extends SceneTree
var failed:=false
var gd: Node
var game: Node
var output:="user://mailroad_v16_input_screens"
func _initialize() -> void: call_deferred("_run")
func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw
func check(ok: bool,title: String) -> void:
	if ok: print("OK: ",title)
	else:
		failed=true
		push_error(title)
func local_to_window(p: Vector2) -> Vector2:
	var ws:=Vector2(root.size)
	var scale:=minf(ws.x/480.0,ws.y/270.0)
	return (ws-Vector2(480,270)*scale)*0.5+p*scale
func touch(id: int,p: Vector2,pressed: bool,canceled: bool=false) -> void:
	var ev:=InputEventScreenTouch.new()
	ev.index=id
	ev.position=local_to_window(p)
	ev.pressed=pressed
	ev.canceled=canceled
	Input.parse_input_event(ev)
func mouse(p: Vector2,pressed: bool,device: int=0) -> void:
	var ev:=InputEventMouseButton.new()
	ev.position=local_to_window(p)
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=pressed
	ev.device=device
	Input.parse_input_event(ev)
func key(code: int,pressed: bool) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.pressed=pressed
	Input.parse_input_event(ev)
func land() -> void:
	for i in 100:
		if game.player.is_on_floor() and game.player.velocity.y>=0.0: return
		await frames(1)
func image(name: String) -> void:
	await frames(2)
	root.get_texture().get_image().save_png(output.path_join(name+".png"))
func launch() -> void:
	gd.configure_run("story",0,true)
	change_scene_to_file("res://scenes/main.tscn")
	await frames(8)
	game=current_scene
	for o in game.objects.get_children():
		game.objects.remove_child(o)
		o.queue_free()
	game._entry_index=game._entries.size()
func _run() -> void:
	gd=root.get_node("GameData")
	gd.difficulty=1
	gd.voice_volume=0
	gd.apply_audio()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size=Vector2i(960,540)
	await launch()
	var j: int=game.player._jump_serial
	touch(0,Vector2(250,150),true)
	touch(0,Vector2(250,150),false)
	await frames(3)
	check(game.player._jump_serial==j+1 and game.player.velocity.y<0.0,"fast down/up in one frame produces short jump")
	await land()
	for size in [Vector2i(960,540),Vector2i(800,600),Vector2i(1200,600)]:
		root.size=size
		await frames(4)
		touch(1,Vector2(28,252),true)
		await frames(3)
		check(game.player.crouching,"crouch hitbox at actual window %s"%str(root.size))
		await image("hud-%d-%d"%[root.size.x,root.size.y])
		j=game.player._jump_serial
		touch(1,Vector2(28,252),false)
		touch(0,Vector2(250,150),true)
		touch(0,Vector2(250,150),false)
		await frames(3)
		check(not game.player.crouching and game.player._jump_serial==j+1,"same-frame release→jump at %s"%str(root.size))
		await land()
	root.size=Vector2i(960,540)
	await frames(4)
	# Holding two separate crouch fingers; release/cancel independently.
	touch(1,Vector2(28,252),true)
	touch(2,Vector2(40,247),true)
	await frames(3)
	check(game.player.crouching,"two crouch fingers held")
	touch(1,Vector2(28,252),false)
	await frames(3)
	check(game.player.crouching,"releasing one finger leaves second crouch active")
	j=game.player._jump_serial
	touch(3,Vector2(250,150),true)
	touch(3,Vector2(250,150),false)
	await frames(2)
	check(game.player._jump_serial==j,"crouch takes priority over simultaneous jump tap")
	touch(2,Vector2(40,247),false,true)
	touch(0,Vector2(250,150),true)
	touch(0,Vector2(250,150),false)
	await frames(3)
	check(not game.player.crouching and game.player._jump_serial==j+1,"canceled crouch touch immediately allows jump")
	await land()
	# Mouse and synthetic emulation events are not double counted.
	mouse(Vector2(28,252),true)
	await frames(3)
	check(game.player.crouching,"real mouse hold crouches")
	j=game.player._jump_serial
	mouse(Vector2(28,252),false)
	mouse(Vector2(250,150),true)
	mouse(Vector2(250,150),false)
	await frames(3)
	check(game.player._jump_serial==j+1,"same-frame mouse release→jump")
	await land()
	j=game.player._jump_serial
	touch(0,Vector2(250,150),true)
	mouse(Vector2(250,150),true,InputEvent.DEVICE_ID_EMULATION)
	touch(0,Vector2(250,150),false)
	mouse(Vector2(250,150),false,InputEvent.DEVICE_ID_EMULATION)
	await frames(4)
	check(game.player._jump_serial==j+1,"touch-generated mouse cannot double jump")
	await land()
	# Landing buffer catches taps during final 100 ms of descent.
	j=game.player._jump_serial
	touch(0,Vector2(250,150),true)
	await frames(4)
	for i in 100:
		if game.player.velocity.y>0.0 and game.player.position.y>196.0: break
		await frames(1)
	touch(0,Vector2(250,150),false)
	touch(1,Vector2(250,150),true)
	touch(1,Vector2(250,150),false)
	await frames(12)
	check(game.player._jump_serial==j+2,"tap just before landing buffered into next jump")
	await land()
	# Pause with another finger while crouch held, ensuring old release is safe.
	touch(1,Vector2(28,252),true)
	await frames(2)
	touch(2,Vector2(444,23),true)
	touch(2,Vector2(444,23),false)
	await frames(2)
	check(game.status=="pause" and not game.player.crouching and game._touch_actions.is_empty(),"pause clears all held control state")
	touch(1,Vector2(28,252),false)
	touch(0,Vector2(240,154),true)
	await frames(2)
	touch(0,Vector2(240,154),false)
	await frames(3)
	check(game.status=="running","actual touch resumes game")
	j=game.player._jump_serial
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(3)
	check(game.player._jump_serial==j+1,"keyboard quick jump after pause")
	await land()
	key(KEY_DOWN,true)
	await frames(3)
	j=game.player._jump_serial
	key(KEY_DOWN,false)
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(3)
	check(not game.player.crouching and game.player._jump_serial==j+1,"keyboard crouch release→jump works")
	await land()
	touch(0,Vector2(28,252),true)
	await frames(3)
	game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await frames(2)
	check(game.status=="pause" and not game.player.crouching and game._touch_actions.is_empty(),"focus loss clears held touches and pauses")
	game._resume_run()
	touch(0,Vector2(28,252),false)
	j=game.player._jump_serial
	touch(1,Vector2(250,150),true)
	touch(1,Vector2(250,150),false)
	await frames(3)
	check(game.player._jump_serial==j+1,"jump works after focus-loss reset")
	await land()
	# Screenshot real hawk and Gezzavi signage, on actual game render.
	game._spawn_entry({"kind":"hazard","x":game.player.position.x+260,"obstacle":7})
	game._spawn_entry({"kind":"hazard","x":game.player.position.x+150,"obstacle":6,"plaque":"Gezzavi"})
	game._spawn_entry({"kind":"hazard","x":game.player.position.x+220,"obstacle":5})
	await frames(10)
	await image("01-hawk-and-Gezzavi")
	# A real crouched frame; button stays left of the character.
	touch(0,Vector2(28,252),true)
	await frames(8)
	await image("02-round-crouch")
	touch(0,Vector2(28,252),false)
	for o in game.objects.get_children():
		game.objects.remove_child(o)
		o.queue_free()
	game._spawn_entry({"kind":"hazard","x":game.player.position.x+145,"obstacle":7})
	touch(0,Vector2(28,252),true)
	var hawk: Node=game.objects.get_child(game.objects.get_child_count()-1)
	for n in 75:
		if hawk.position.x-game.player.position.x<23.0: break
		await frames(1)
	await image("03-hawk-low-pass")
	touch(0,Vector2(28,252),false)
	game._stop_audio()
	game._return_to_menu()
	await frames(8)
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(300)
	quit(1 if failed else 0)
