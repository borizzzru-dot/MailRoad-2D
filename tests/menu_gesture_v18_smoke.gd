extends SceneTree
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	var gd:=root.get_node("GameData")
	gd.voice_volume=0.0
	gd.reduced_motion=false
	change_scene_to_file("res://scenes/main_menu.tscn")
	for i in 4: await process_frame
	var menu:=current_scene
	var gestures:Dictionary={}
	for skin in ["post","mint","blossom","eclipse"]:
		gd.skin_id=skin
		menu._show_home()
		for row in menu.REACTION_ZONES:
			var zone:String=row[0]
			if gestures.has(skin+zone):continue
			var point:Vector2=menu.avatar.get_global_transform_with_canvas()*(row[1].get_center()-Vector2(128,240))
			var tap:=InputEventScreenTouch.new()
			tap.position=point
			tap.pressed=true
			menu._input(tap)
			var gesture:Node2D=menu._gesture
			assert(gesture.visible and gesture.active_zone==zone,zone)
			gesture.step(0.66)
			assert(gesture.visible and gesture.blend>0.95)
			assert(gesture.material==menu.avatar.material)
			gestures[skin+zone]=gesture.pose_signature
			assert(menu.avatar.self_modulate.a==0.0)
			if DisplayServer.get_name()!="headless" and skin=="post" and not OS.get_environment("MAILROAD_CAPTURE_DIR").is_empty():
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(OS.get_environment("MAILROAD_CAPTURE_DIR").path_join(zone+".png"))
			menu._process(10.0)
			assert(not gesture.visible and menu.avatar.self_modulate.a==1.0)
	assert(gestures.size()==28)
	gd.reduced_motion=true
	menu._show_home()
	var tap:=InputEventScreenTouch.new()
	tap.position=menu.avatar.get_global_transform_with_canvas()*(Vector2(128,52)-Vector2(128,240))
	tap.pressed=true
	menu._input(tap)
	assert(not menu._gesture.visible and menu._reaction_card.visible)
	menu._show_routes()
	assert(not menu._gesture.visible)
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await create_timer(0.4).timeout
	print("PASS: 28 zone/skin pairs, reduced motion and navigation cleanup")
	quit()
