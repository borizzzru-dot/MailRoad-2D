extends Node
## An independent quiet soundtrack, persistent across scene changes.
## No gameplay save fields are touched; settings live in user://music.cfg.

const MUSIC_PATH := "res://assets/music/sakura_morning.ogg"
const SAVE_PATH := "user://music.cfg"
const MUSIC_BUS := "Музыка"
const VOICE_BUS := "Реплики"
const DEFAULT_VOLUME := 0.35
const VOICE_DUCK := 0.38 # about -8.4 dB while an audible line is playing
const PAUSE_DUCK := 0.68

var volume: float = DEFAULT_VOLUME
var player: AudioStreamPlayer
var _tempo := 1.0
var _gain: float = 0.0
var _music_bus_index: int = -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_volume()
	_music_bus_index = AudioServer.get_bus_index(MUSIC_BUS)
	if _music_bus_index < 0:
		AudioServer.add_bus()
		_music_bus_index = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(_music_bus_index, MUSIC_BUS)
	AudioServer.set_bus_mute(_music_bus_index, volume <= 0.0)
	player = AudioStreamPlayer.new()
	player.name = "BackgroundMusic"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.bus = MUSIC_BUS
	player.volume_db = -80.0
	add_child(player)
	if ResourceLoader.exists(MUSIC_PATH):
		var stream := load(MUSIC_PATH) as AudioStreamOggVorbis
		if stream != null:
			stream.loop = true
			stream.loop_offset = 0.0
			player.stream = stream
			player.play()
	set_process(player.stream != null)

func set_volume(value: float) -> void:
	if not is_finite(value):
		return
	var new_volume := clampf(value, 0.0, 1.0)
	if is_equal_approx(volume, new_volume):
		return
	volume = new_volume
	if _music_bus_index >= 0:
		AudioServer.set_bus_mute(_music_bus_index, volume <= 0.0)
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "music", volume)
	cfg.save(SAVE_PATH)

func _load_volume() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var stored := float(cfg.get_value("settings", "music", DEFAULT_VOLUME))
		if is_finite(stored):
			volume = clampf(stored, 0.0, 1.0)

func _audible_voice() -> bool:
	var idx := AudioServer.get_bus_index(VOICE_BUS)
	if idx < 0 or AudioServer.is_bus_mute(idx) or AudioServer.get_bus_volume_db(idx) <= -40.0:
		return false
	for node in get_tree().get_nodes_in_group("music_duck_voice"):
		if node is AudioStreamPlayer and node.playing and not node.stream_paused:
			return true
	var scene := get_tree().current_scene
	if scene != null:
		var speech := scene.get_node_or_null("Speech")
		if speech is AudioStreamPlayer and speech.playing and not speech.stream_paused:
			return true
	return false

func _target_gain() -> float:
	if _audible_voice():
		return volume * VOICE_DUCK
	return volume * PAUSE_DUCK if get_tree().paused else volume

func set_run_speed(speed: float, start_speed: float) -> void:
	# Gentle transport acceleration, only on the music stream. Endless
	# speeds may be unbounded, but the music should remain listenable.
	_tempo=1.0+0.16*clampf((speed-start_speed)/175.0,0.0,1.0)

func reset_tempo() -> void:
	_tempo=1.0

func _process(delta: float) -> void:
	if player == null:
		return
	player.pitch_scale = lerpf(player.pitch_scale,_tempo,1.0-exp(-delta*2.6))
	var target := _target_gain()
	# A short attack and slower recovery avoid jarring changes between lines.
	var tau := 0.13 if target < _gain else 0.65
	_gain = lerpf(_gain, target, 1.0 - exp(-delta / tau))
	player.volume_db = linear_to_db(maxf(0.0001, _gain))

func _notification(what: int) -> void:
	if not is_instance_valid(player):
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		player.stream_paused = false

func stop_for_exit() -> void:
	# Releases the decoder; wait briefly before quitting so the audio thread can finish.
	set_process(false)
	if is_instance_valid(player):
		player.stop()
		player.stream = null

func _exit_tree() -> void:
	stop_for_exit()
