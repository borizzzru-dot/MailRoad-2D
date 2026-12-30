extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _touch_at(p: Vector2) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = p
	t.pressed = true
	root.push_input(t, true)
	await process_frame
	t = InputEventScreenTouch.new()
	t.index = 0
	t.position = p
	t.pressed = false
	root.push_input(t, true)
	await process_frame
func _run() -> void:
	change_scene_to_file("res://scenes/main_menu.tscn")
	await process_frame
	await process_frame
	var menu := current_scene
	for button in menu.find_children("*", "Button", true, false):
		if button.text == "Выход":
			button.pressed.emit()
			break
	await process_frame
	if menu.current_screen != "exit":
		push_error("Exit confirmation not shown")
		quit(1)
		return
	for button in menu.find_children("*", "Button", true, false):
		if button.text == "Выйти":
			print("OK exit confirmation shown, exiting via button")
			button.pressed.emit()
			break
	await create_timer(2.0).timeout
	push_error("Exit button did not quit")
	quit(1)
