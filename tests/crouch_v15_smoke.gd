extends SceneTree
var gd: Node
var level: Node
var failed := false
func _initialize() -> void:
	call_deferred("_run")
func wait_frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func assert_ok(ok: bool, title: String) -> void:
	if not ok:
		failed=true
		push_error(title)
	else: print("OK: ",title)
func launch() -> void:
	gd.configure_run("story",0,true)
	change_scene_to_file("res://scenes/main.tscn")
	await wait_frames(8)
	level=current_scene
	for o in level.objects.get_children():
		level.objects.remove_child(o)
		o.queue_free()
	level._entry_index=level._entries.size()
func _run() -> void:
	gd=root.get_node("GameData")
	await launch()
	level._spawn_entry({"kind":"hazard","x":level.player.position.x+90,"obstacle":6})
	var health: int = level.hearts
	await wait_frames(65)
	assert_ok(level.hearts<health,"standing hits overhead barrier")
	level._stop_audio()
	await launch()
	var key := InputEventKey.new()
	key.keycode=KEY_DOWN
	key.pressed=true
	Input.parse_input_event(key)
	await wait_frames(3)
	assert_ok(level.player.crouching,"physical keyboard down crouches")
	level._spawn_entry({"kind":"hazard","x":level.player.position.x+90,"obstacle":6})
	health=level.hearts
	await wait_frames(65)
	assert_ok(level.hearts==health and level.safe_ducks==1,"holding down clears same overhead without damage")
	key=InputEventKey.new()
	key.keycode=KEY_DOWN
	key.pressed=false
	Input.parse_input_event(key)
	await wait_frames(3)
	assert_ok(not level.player.crouching,"releasing down stands")
	level._stop_audio()
	await launch()
	level._spawn_entry({"kind":"hazard","x":level.player.position.x+65,"obstacle":6})
	health=level.hearts
	level.player.request_jump()
	await wait_frames(65)
	assert_ok(level.hearts<health,"jump cannot clear overhead, crouch is required")
	level._stop_audio()
	level._return_to_menu()
	await wait_frames(8)
	OS.delay_msec(450)
	await wait_frames(10)
	# Release the looping music decoder before test-scene shutdown.
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit(1 if failed else 0)
