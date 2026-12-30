extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error("Music smoke: " + label)

func _run() -> void:
	await process_frame
	var manager = root.get_node_or_null("MusicManager")
	if manager == null:
		push_error("MusicManager autoload missing")
		quit(1)
		return
	var player: AudioStreamPlayer = manager.player
	_check(player != null, "Music player exists")
	if player == null:
		quit(1)
		return
	_check(player.stream is AudioStreamOggVorbis, "OGG asset imported")
	if player.stream is AudioStreamOggVorbis:
		_check(player.stream.loop and is_zero_approx(player.stream.loop_offset), "Stream loops from beginning")
		_check(absf(player.stream.get_length() - 173.4) < 0.5, "Track duration")
	_check(player.playing, "Background playback starts")
	_check(manager.get_child_count() == 1, "Only one persistent music player")
	var music_bus := AudioServer.get_bus_index("Музыка")
	_check(music_bus >= 0 and player.bus == "Музыка", "Separate music bus")
	_check(is_equal_approx(manager.volume, manager.DEFAULT_VOLUME), "Quiet default volume")
	manager.set_volume(0.72)
	var config := ConfigFile.new()
	_check(config.load(manager.SAVE_PATH) == OK, "Independent settings saved")
	_check(is_equal_approx(float(config.get_value("settings", "music", 0.0)), 0.72), "Volume config value")
	manager.set_volume(-1.0)
	_check(is_zero_approx(manager.volume) and AudioServer.is_bus_mute(music_bus), "Mute clamped and applied")
	manager.set_volume(2.0)
	_check(is_equal_approx(manager.volume, 1.0) and not AudioServer.is_bus_mute(music_bus), "Upper clamp and unmute")
	manager.set_volume(manager.DEFAULT_VOLUME)
	_check(is_equal_approx(manager._target_gain(), manager.DEFAULT_VOLUME), "Normal music gain")
	var voice_bus := AudioServer.get_bus_index("Реплики")
	if voice_bus < 0:
		AudioServer.add_bus()
		voice_bus = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(voice_bus, "Реплики")
	var voice := AudioStreamPlayer.new()
	voice.bus = "Реплики"
	voice.process_mode = Node.PROCESS_MODE_ALWAYS
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 22050
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(44100 * 3)
	wave.data = samples
	voice.stream = wave
	root.add_child(voice)
	voice.add_to_group("music_duck_voice")
	AudioServer.set_bus_mute(voice_bus, false)
	AudioServer.set_bus_volume_db(voice_bus, 0.0)
	voice.play()
	_check(is_equal_approx(manager._target_gain(), manager.DEFAULT_VOLUME * manager.VOICE_DUCK), "Dialogue duck")
	voice.stream_paused = true
	_check(is_equal_approx(manager._target_gain(), manager.DEFAULT_VOLUME), "Paused dialogue does not duck")
	voice.stream_paused = false
	AudioServer.set_bus_mute(voice_bus, true)
	_check(is_equal_approx(manager._target_gain(), manager.DEFAULT_VOLUME), "Muted speech does not duck")
	voice.stop()
	voice.queue_free()
	AudioServer.set_bus_mute(voice_bus, false)
	paused = true
	_check(is_equal_approx(manager._target_gain(), manager.DEFAULT_VOLUME * manager.PAUSE_DUCK), "Pause menu gain")
	paused = false
	manager.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(player.stream_paused, "Background OS pause")
	manager.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(not player.stream_paused, "OS resume")
	var music_id := player.get_instance_id()
	var error := change_scene_to_file("res://scenes/main_menu.tscn")
	_check(error == OK, "Menu scene change")
	for i in range(4):
		await process_frame
	_check(manager.player.get_instance_id() == music_id and manager.player.playing, "Same stream across scene change")
	_check(manager.get_child_count() == 1, "No duplicate stream after scene transition")
	# Let the audio server release its active Vorbis decoder before the smoke exits.
	manager.stop_for_exit()
	await create_timer(0.35).timeout
	if failures.is_empty():
		print("MUSIC SMOKE PASSED: asset, looping, persistence, mute, voice duck, pause, single persistent player")
	quit(0 if failures.is_empty() else 1)
