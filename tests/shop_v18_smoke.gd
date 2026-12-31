extends SceneTree
## Run with godot --path . --script tests/shop_v18_smoke.gd.
## Touch points are design coordinates transformed through the stretched window.
var failures := 0
var save_game: Node
var music: Node
var menu: Node

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error("SHOP18: " + message)
		failures += 1

func tap(point: Vector2, touch: bool = true) -> void:
	var actual := point * Vector2(root.size) / Vector2(480,270)
	for pressed in [true,false]:
		if touch:
			var t := InputEventScreenTouch.new()
			t.position = actual
			t.index = 0
			t.pressed = pressed
			Input.parse_input_event(t)
		else:
			var m := InputEventMouseButton.new()
			m.position = actual
			m.button_index = MOUSE_BUTTON_LEFT
			m.pressed = pressed
			Input.parse_input_event(m)
		await process_frame

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("MAILROAD_CAPTURE_DIR")
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		check(root.get_texture().get_image().save_png(folder.path_join(filename)) == OK, "screenshot "+filename)

func _run() -> void:
	save_game = root.get_node("GameData")
	music = root.get_node("MusicManager")
	root.size = Vector2i(960,540)
	var path: String = save_game.SAVE_PATH
	var existing := FileAccess.file_exists(path)
	var old := FileAccess.get_file_as_bytes(path) if existing else PackedByteArray()
	var cfg := ConfigFile.new()
	cfg.set_value("story","medal_0",1)
	cfg.set_value("other","retain",123)
	cfg.set_value("checkpoint","schema",16)
	cfg.set_value("checkpoint","state",{"route":1,"delivered":2,"elapsed":90.0,"hearts":1,"difficulty":1,"seed":10})
	check(cfg.save(path) == OK, "test fixture")
	save_game.load_save()
	check(save_game.coins == 12 and save_game.route_checkpoint.elapsed == 60.0, "v17 credit & checkpoints")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await process_frame
	await process_frame
	await process_frame
	menu = current_scene
	var pet := menu.get_node("Chrome/HomePet")
	check(pet.kind == "snow", "default white puppy")
	await tap(Vector2(52,220))
	check(pet._speech_left > 0.0 and menu._reaction_id.is_empty(), "tap barks without Sakura response")
	await capture("shop18-home.png")
	await tap(Vector2(326,198))
	check(menu.current_screen == "shop", "enter store")
	await tap(Vector2(328,168))
	check(menu.get_node("Chrome/ShopAction").disabled and not save_game.buy_or_equip("blossom"), "insufficient funds")
	await tap(Vector2(325,135))
	var fitting := menu.find_child("Fitting",true,false)
	check(fitting.current_skin == "mint" and fitting.material != null and save_game.skin_id == "post", "preview only")
	await capture("shop18-mint.png")
	await tap(Vector2(320,236))
	check(save_game.skin_id == "mint" and save_game.coins == 0, "purchase & apply")
	await tap(Vector2(320,101))
	await tap(Vector2(320,236))
	check(save_game.skin_id == "post", "switch back")
	await tap(Vector2(320,135))
	await tap(Vector2(320,236))
	save_game.load_save()
	check(save_game.skin_id == "mint" and save_game.coins == 0, "no recurring charge or repeated legacy bonus")
	save_game.configure_run("endless")
	save_game.save_record(99)
	save_game.save_record(180)
	save_game.save_record(180)
	check(save_game.coins == 18, "unlimited reward once")
	await tap(Vector2(391,68))
	await tap(Vector2(310,150))
	check(menu.find_child("PetPreview",true,false).kind == "shiba", "preview second pet")
	await capture("shop18-shiba.png")
	await tap(Vector2(312,235))
	save_game.load_save()
	check(save_game.coins == 0 and save_game.pet_id == "shiba" and save_game.skin_id == "mint", "persist pair")
	await tap(Vector2(54,32))
	check(menu.current_screen == "home" and menu.avatar.current_skin == "mint" and menu.get_node("Chrome/HomePet").kind == "shiba", "equipped pair on home")
	await capture("shop18-pair.png")
	var player: Node = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	check(player.get_node("Visual").current_skin == "mint" and player.get_node("Visual").material != null, "gameplay dye")
	player.queue_free()
	save_game.configure_run("story",0)
	save_game.finish_route(0,30,1,false)
	check(save_game.coins == 0, "no award for defeat")
	save_game.finish_route(0,30,1,true)
	check(save_game.coins == 12, "completed story payment")
	check(cfg.load(path) == OK and cfg.get_value("other","retain") == 123, "retain unknown parameters")
	if existing:
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_buffer(old)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	music.stop_for_exit()
	OS.delay_msec(450)
	await create_timer(0.35).timeout
	print("SHOP18: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
