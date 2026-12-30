extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: PackedScene = load("res://addons/mailroad_updater/update_panel.tscn")
	var panel: VBoxContainer = scene.instantiate()
	var parent := VBoxContainer.new()
	parent.size = Vector2(320, 170)
	root.add_child(parent)
	parent.add_child(panel)
	await process_frame
	await process_frame
	assert(panel.get_node("Version").text.begins_with("Версия: "))
	assert(panel.get_node("Actions/Main").text == "Страница релизов")
	assert("Android" in panel.get_node("Status").text)
	print("Updater bounds ", panel.size, " minimum ", panel.get_minimum_size())
	if panel.get_minimum_size().y > 170 or panel.size.y > 170:
		push_error("Updater minimum height exceeded")
		quit(1)
		return
	print("PASS updater scene on desktop; min size ", panel.get_minimum_size())
	parent.queue_free()
	await process_frame
	# Release the looping music decoder before test-scene shutdown.
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit()
