extends SceneTree

# Use an isolated user data directory: advancing deliveries writes a checkpoint.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var gd := root.get_node("GameData")
	gd.unlocked = 9
	gd.voice_volume = 1.0
	gd.subtitles = true
	change_scene_to_file("res://scenes/main_menu.tscn")
	for i in 8: await process_frame
	current_scene._show_routes()
	current_scene._select_map_page(1)
	var route := current_scene.find_child("Route5",true,false) as Button
	assert(not route.disabled)
	route.pressed.emit()
	for i in 10: await process_frame
	var game := current_scene
	assert(game._chapter == 4)
	game._skip_dialogue()
	for gate in 3:
		game.bag = game.REQUIRED
		game._campaign_elapsed = (gate + 1) * gd.CAMPAIGN_GATE_SECONDS
		game.player.position.x = game._goals[gate]
		game._check_gate()
		var clip := "res://assets/voices/c5_%02d.ogg" % [2,5,7][gate]
		assert(game.voice.playing and game.voice.stream.resource_path == clip)
		var nodes: Array = game._modal.get_children()
		assert(nodes.any(func(n): return n is Label and n.text == "Пекарь"))
		assert(nodes.any(func(n): return n is Sprite2D and "/baker" in n.texture.resource_path))
		var replay: Button = nodes.filter(func(n): return n is Button and n.text == "Повторить")[0]
		game.voice.stop()
		replay.pressed.emit()
		assert(game.voice.playing and game.voice.stream.resource_path == clip)
		print("PASS: ", clip)
		game._skip_dialogue()
	game._stop_audio()
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit()
