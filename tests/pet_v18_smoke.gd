extends SceneTree
## All companions, with synthetic time; no waiting for random chatter.
var failures := 0

func check(ok: bool, title: String) -> void:
	if not ok:
		push_error("Pet: " + title)
		failures += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var data := root.get_node("GameData")
	var prev := [data.subtitles, data.effects_volume, data.reduced_motion]
	data.subtitles = true
	data.effects_volume = 0.8
	data.reduced_motion = false
	var dog = load("res://scripts/pet.gd").new()
	root.add_child(dog)
	dog.position = Vector2(52,237)
	for style in ["snow", "shiba", "coal"]:
		dog.configure(style, "menu")
		dog.position = Vector2(52,237)
		check(not dog.tap(Vector2(109,220)), "does not cover Sakura")
		check(dog.tap(Vector2(54,209)), "valid target")
		check(dog._sound.playing and dog._sound.bus == &"Эффекты", "bark via effects")
		var first: int = dog._call
		dog.tap(Vector2(54,209))
		check(dog._call == first, "no duplicated tap")
		check(dog._bubble.visible, "caption")
		dog.hush()
		check(not dog._bubble.visible and not dog._sound.playing, "hush")
		dog.configure(style, "shop")
		check(not dog.tap(Vector2(54,209)), "shop input goes through")
		dog.configure(style, "run")
		var ground := Vector2(317,225)
		var frames := {}
		for i in 60:
			dog.follow(1.0/60.0,ground,240.0,0,false,true)
			frames[dog._sprite.frame] = true
		check(frames.size()==16 and dog.position==ground, "run gait")
		dog.follow(0.02,ground,240.0,48,false,true)
		check(dog._sprite.position.y < -30 and dog._sprite.frame%48 in range(32,38), "jump")
		dog.follow(0.02,ground,240.0,0,true,true)
		check(dog._sprite.position.y == 0 and dog._sprite.frame%48 in range(38,43), "crouch")
		dog._next_call = 0.0
		dog.follow(0.02,ground,240.0,0,false,false)
		check(not dog._sound.playing, "quiet during speech")
		dog.follow(4.2,ground,240.0,0,false,true)
		check(dog._sound.playing and dog._bubble.visible and dog._next_call >= 23.0, "occasional bark")
		dog.follow(0.02,ground,240.0,0,false,false)
		check(not dog._sound.playing and not dog._bubble.visible, "speech priority")
	dog.configure("unknown", "menu")
	data.effects_volume = 0.0
	data.subtitles = false
	data.reduced_motion = true
	dog.tap(dog.position)
	check(dog.kind=="snow" and not dog._sound.playing and dog._bubble.visible, "muted, fallback and caption")
	dog.free()
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await create_timer(0.3).timeout
	data.subtitles = prev[0]
	data.effects_volume = prev[1]
	data.reduced_motion = prev[2]
	print("Pet smoke: three styles, bark, input, movement, mute, failures=", failures)
	quit(int(failures>0))
