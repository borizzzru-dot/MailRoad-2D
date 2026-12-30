extends SceneTree
var snapshots := 0
var failed := false
var output := "user://mailroad_screens"
var scale_to_window := Vector2(2.0,2.0)

func _initialize() -> void:
	call_deferred("_run")

func wait_frame(n: int = 2) -> void:
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw

func picture(name: String) -> void:
	await wait_frame(3)
	var im := root.get_texture().get_image()
	if im == null or im.is_empty():
		push_error("No rendered frame for " + name)
		failed = true
		return
	im.save_png(output.path_join(name + ".png"))
	snapshots += 1
	print("OK screenshot ", name, ": ",im.get_size())

func click(point: Vector2, touch: bool = true) -> void:
	var p := point * scale_to_window
	if touch:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = p
		ev.pressed = true
		Input.parse_input_event(ev)
		await wait_frame(2)
		var up := InputEventScreenTouch.new()
		up.index = 0
		up.position = p
		up.pressed = false
		Input.parse_input_event(up)
	else:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = p
		ev.pressed = true
		Input.parse_input_event(ev)
		await wait_frame(2)
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT
		up.position = p
		up.pressed = false
		Input.parse_input_event(up)
	await wait_frame(3)

func assert_ok(condition: bool, message: String) -> void:
	if not condition:
		push_error("FAIL: " + message)
		failed = true
	else:
		print("OK: " + message)

func _run() -> void:
	var gd := root.get_node("GameData")
	gd.unlocked = 9
	gd.route_checkpoint.clear()
	gd.xp = 1600
	gd.records = [248,248,248,248,248,248,248,248,248,248] as Array[int]
	gd.medals = [3,3,3,3,3,3,3,3,3,3] as Array[int]
	gd.voice_volume = 0 # Screenshots only; don't overlap real audio.
	gd.apply_audio()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(960,540)
	scale_to_window = Vector2(root.size) / Vector2(480,270)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await wait_frame(6)
	await picture("01-menu")
	await click(Vector2(396,159))
	assert_ok(current_scene.current_screen=="settings", "actual touch settings")
	if current_scene.current_screen != "settings":
		await click(Vector2(396,159),false)
	await picture("02-settings")
	if current_scene.current_screen=="settings":
		await click(Vector2(405,28))
		assert_ok(current_scene.current_screen=="licenses","actual touch license notices")
		await picture("02b-voice-notices")
		await click(Vector2(57,35))
	if current_scene.current_screen=="settings":
		await click(Vector2(239,224))
		assert_ok(current_scene.current_screen=="update","actual touch updater")
		await picture("03-update")
		await click(Vector2(57,35))
		await click(Vector2(57,35))
	await click(Vector2(336,64))
	assert_ok(current_scene.current_screen=="routes","actual touch story menu")
	await picture("04-routes")
	await click(Vector2(413,28))
	assert_ok(current_scene.current_screen=="city","actual touch schematic")
	await picture("04b-city")
	await click(Vector2(57,35))
	await click(Vector2(239,241))
	await picture("04c-new-districts")
	assert_ok(current_scene.find_child("Route5",true,false)!=null,"map page 2")
	await click(Vector2(130,241))
	await click(Vector2(130,120))
	await wait_frame(6)
	if not current_scene.has_method("_resume_run"):
		push_error("Could not reach actual game from touch")
		quit(1)
		return
	var level := current_scene
	assert_ok(level.status=="dialogue","actual touch route opens dialogue")
	await picture("05-dialogue")
	await click(Vector2(82,234))
	assert_ok(level.status=="running","actual touch dialogue skip")
	await wait_frame(8)
	await picture("06-route1")
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = Vector2(28,252)*scale_to_window
	touch.pressed = true
	Input.parse_input_event(touch)
	await wait_frame(7)
	assert_ok(level.player.crouching,"real touch hold crouches")
	await picture("06b-crouch")
	touch = InputEventScreenTouch.new()
	touch.index = 0
	touch.position = Vector2(28,252)*scale_to_window
	touch.pressed = false
	Input.parse_input_event(touch)
	await wait_frame(5)
	assert_ok(not level.player.crouching,"real touch release stands")
	await click(Vector2(250,150))
	assert_ok(level.player.visual.animation=="jump","actual touch jump")
	await picture("07-jump")
	await click(Vector2(444,23))
	assert_ok(level.status=="pause","actual touch pause")
	await picture("08-pause")
	await click(Vector2(240,154))
	assert_ok(level.status=="running","actual touch resume")
	level._stop_audio()
	for c in range(1,8):
		gd.configure_run("story",c,true)
		change_scene_to_file("res://scenes/main.tscn")
		await wait_frame(14)
		await picture("0%d-route%d" % [8+c,c+1])
		current_scene._stop_audio()
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(250)
	quit(1 if failed else 0)
