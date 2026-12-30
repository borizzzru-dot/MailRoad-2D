extends SceneTree
## Run with godot --path . --script tests/menu_v16_smoke.gd.
## Touch points are design coordinates transformed through the stretched window.
var failures := 0
var save_game: Node
var music: Node
var menu: Node

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error("MENU16: " + message)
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
	var saved_voice: float = save_game.voice_volume
	var saved_motion: bool = save_game.reduced_motion
	var saved_subtitles: bool = save_game.subtitles
	var saved_music: float = music.volume
	save_game.voice_volume = 1.0
	save_game.subtitles = true
	save_game.reduced_motion = false
	save_game.apply_audio()
	root.size = Vector2i(960,540)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await process_frame
	await process_frame
	await process_frame
	menu = current_scene
	check(menu.current_screen == "home", "home")
	check(menu.menu_voice.bus == &"Реплики", "speech bus")
	check(menu.menu_voice.is_in_group("music_duck_voice"), "music ducking group")
	check(not menu._reaction_card.visible and menu._reaction_caption.text.is_empty(), "idle has no prompt or card")
	await capture("home.png")
	var points := [
		["hat",Vector2(128,52)], ["hair",Vector2(98,85)], ["face",Vector2(139,83)],
		["uniform",Vector2(121,111)], ["bag",Vector2(96,155)], ["hands",Vector2(118,154)],
		["shoes",Vector2(128,226)]
	]
	var expected_count := 0
	for i in points.size():
		var zone: String = points[i][0]
		var point: Vector2 = Vector2(104,239) + (points[i][1]-Vector2(128,240))*0.6
		var seen: Dictionary = {}
		var previous := ""
		for attempt in 4:
			var count: int = menu._reaction_count
			await tap(point,(i+attempt)%2 == 0)
			expected_count += 1
			check(menu._reaction_count == count+1, "single response "+zone)
			check(menu._reaction_id == zone, "localized zone "+zone)
			var variant: String = menu._reaction_variant
			var found := false
			for reaction in menu.REACTIONS[zone]:
				if reaction.id == variant:
					found = reaction.line == menu._reaction_caption.text
			check(found, "exact caption and variant "+zone)
			check(variant != previous, "no repeated reply "+zone)
			previous = variant
			if attempt<3: seen[variant] = true
			check(menu._reaction_card.visible,"speech card during response "+zone)
			check(ResourceLoader.exists("res://assets/voices/%s.ogg" % variant),"localized asset "+variant)
			check(menu.menu_voice.stream != null and menu.menu_voice.playing,"localized playback "+variant)
			check(menu._reaction_caption.get_line_count() <= menu._reaction_caption.get_visible_line_count(), "caption fits "+zone)
			check(menu._reaction_remaining > 0, "cooldown "+zone)
			check(menu._reaction_marker.visible, "marker "+zone)
			await tap(point, true)
			check(menu._reaction_count == count+1, "no restart on rapid taps "+zone)
			if attempt==0 and (zone == "face" or zone == "shoes"):
				await capture("reaction_"+zone+".png")
			menu._process(20.0)
			check(menu._reaction_id.is_empty() and not menu._reaction_card.visible and menu._reaction_caption.text.is_empty(), "timer clears response "+zone)
		check(seen.size()==3, "all three variants before cycle refill "+zone)
	check(menu._reaction_count == expected_count, "seven independent zones and repeated variants")
	await tap(Vector2(20,205))
	check(menu._reaction_count == expected_count, "tap outside avatar ignored")
	save_game.voice_volume = 0.0
	save_game.subtitles = false
	save_game.reduced_motion = true
	save_game.apply_audio()
	menu._show_home()
	await tap(Vector2(104,239)+(Vector2(139,83)-Vector2(128,240))*0.6)
	var muted_text_found := false
	for row in menu.REACTIONS.face:
		if row.id == menu._reaction_variant and row.line == menu._reaction_caption.text: muted_text_found = true
	check(muted_text_found and menu._reaction_card.visible, "mute fallback caption")
	check(not menu._reaction_marker.visible, "reduced motion")
	check(not menu.menu_voice.playing, "mute does not play")
	await tap(Vector2(395,160))
	check(menu.current_screen == "settings", "settings touch during speech")
	check(menu._reaction_id.is_empty() and not menu.menu_voice.playing, "settings stop reaction")
	var credit: Label = menu.chrome.find_child("DeveloperCredits", true,false)
	check(credit != null and credit.text == "Разработчики: Al29BUYO, Gezzavi","credits exact")
	if credit != null:
		await process_frame
		check(Rect2(12,10,456,250).encloses(credit.get_global_rect()), "credits inside panel")
	var slider: HSlider = menu.chrome.find_child("MusicVolume",true,false)
	check(slider != null,"music slider")
	if slider != null:
		await tap(Vector2(385,148))
		check(music.volume > 0.65 and music.volume < 0.85,"music slider touch and setter")
		var config := ConfigFile.new()
		check(config.load("user://music.cfg") == OK,"music preference persisted")
	await capture("settings.png")
	await tap(Vector2(239,224))
	check(menu.current_screen == "update","existing updater touch coordinates")
	await tap(Vector2(56,35))
	check(menu.current_screen == "settings","update back")
	await tap(Vector2(407,28))
	check(menu.current_screen == "licenses","voice license touch")
	await tap(Vector2(56,35))
	check(menu.current_screen == "settings","license back")
	await tap(Vector2(56,35))
	check(menu.current_screen == "home","settings back")
	await tap(Vector2(330,63))
	check(menu.current_screen == "routes","story button")
	check(menu.chrome.find_child("Route1", true,false) != null,"route button intact")
	await capture("routes.png")
	await tap(Vector2(56,35))
	await tap(Vector2(270,160))
	check(menu.current_screen == "help","help button")
	await capture("help.png")
	save_game.voice_volume = saved_voice
	save_game.subtitles = saved_subtitles
	save_game.reduced_motion = saved_motion
	save_game.apply_audio()
	music.set_volume(saved_music)
	music.stop_for_exit()
	await create_timer(0.35).timeout
	print("MENU16: ", "PASS" if failures == 0 else "FAIL", " ("+str(failures)+" failures)")
	quit(failures)
