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
func check(ok: bool,title: String) -> void:
	if ok: print("OK: ",title)
	else:
		failed=true
		push_error(title)
func launch() -> void:
	gd.configure_run("story",0,true)
	change_scene_to_file("res://scenes/main.tscn")
	await wait_frames(8)
	level=current_scene
	for o in level.objects.get_children():
		level.objects.remove_child(o)
		o.queue_free()
	level._entry_index=level._entries.size()
func spawn_hawk(dx: float) -> Node:
	level._spawn_entry({"kind":"hazard","x":level.player.position.x+dx,"obstacle":7})
	return level.objects.get_child(level.objects.get_child_count()-1)
func _run() -> void:
	gd=root.get_node("GameData")
	gd.difficulty=1
	await launch()
	var hawk:=spawn_hawk(340.0)
	await wait_frames(4)
	var high_y: float=hawk.visual.position.y
	check(high_y < -60 and hawk.shape_node.disabled and hawk._frames.size()==4,"hawk visibly starts above the route, four original animation frames")
	var health: int=level.hearts
	await wait_frames(135)
	check(hawk.visual.position.y>high_y,"hawk swoops downward before crossing")
	check(level.hearts<health,"standing collides with diving hawk")
	level._stop_audio()
	await launch()
	var key:=InputEventKey.new()
	key.keycode=KEY_DOWN
	key.pressed=true
	Input.parse_input_event(key)
	await wait_frames(3)
	check(level.player.crouching,"keyboard crouch active")
	hawk=spawn_hawk(100.0)
	health=level.hearts
	await wait_frames(65)
	check(level.hearts==health and level.safe_ducks==1,"crouching safely avoids hawk")
	key=InputEventKey.new()
	key.keycode=KEY_DOWN
	key.pressed=false
	Input.parse_input_event(key)
	await wait_frames(3)
	check(not level.player.crouching,"release restores standing")
	level._stop_audio()
	await launch()
	hawk=spawn_hawk(72.0)
	health=level.hearts
	level.player.request_jump()
	await wait_frames(65)
	check(level.hearts<health,"full jump cannot bypass hawk's low swoop")
	level._stop_audio()
	level._return_to_menu()
	await wait_frames(8)
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(450)
	await wait_frames(10)
	quit(1 if failed else 0)
