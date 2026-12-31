extends SceneTree
## Focused renderer-level smoke test. No gameplay or save files touched.
const ANIMATOR := preload("res://scripts/sakura_visual.gd")
var failed := false
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, description: String) -> void:
	checks += 1
	if value:
		print("OK: ", description)
	else:
		failed = true
		push_error("FAIL: " + description)

func _run() -> void:
	var sprite := Sprite2D.new()
	sprite.set_script(ANIMATOR)
	root.add_child(sprite)
	await process_frame
	check(sprite.offset == Vector2(-128,-240), "fixed feet pivot")
	check(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "hard pixel nearest sampling")
	var frames: Array = sprite.get("_frames")
	check(frames.size() == 91, "all 91 atlas textures available")
	var atlas_image := Image.load_from_file("res://assets/sakura/sakura_v15.png")
	check(atlas_image != null and not atlas_image.is_empty() and atlas_image.get_size() == Vector2i(2048,3072), "source RGBA atlas dimensions")
	var regions: Dictionary = {}
	var frame_hashes: Dictionary = {}
	var all_within_pivot := true
	var crouch_fits := true
	var index := 0
	for frame in frames:
		regions[frame.region] = true
		check(frame.region.size == Vector2(256,256), "atlas cell is 256x256")
		if atlas_image != null and not atlas_image.is_empty():
			var raster := atlas_image.get_region(Rect2i(frame.region))
			var used := raster.get_used_rect()
			all_within_pivot = all_within_pivot and used.size.x > 0 and used.end.y <= 240 and used.position.x > 0 and used.end.x < 256
			if index >= 63 and index < 79:
				crouch_fits = crouch_fits and used.end.y == 240 and used.size.y <= 105
			var hasher := HashingContext.new()
			hasher.start(HashingContext.HASH_SHA256)
			hasher.update(raster.get_data())
			frame_hashes[hasher.finish().hex_encode()] = true
		index += 1
	check(regions.size() == 91, "every atlas cell region unique")
	check(frame_hashes.size() == 91, "all 91 source images genuinely distinct")
	check(all_within_pivot, "every painted frame has visible art within its cell and feet pivot")
	check(crouch_fits, "every crouch pose is at most 105 pixels tall with aligned feet")
	var visited: Dictionary = {}
	for i in 240:
		sprite.advance_ground(0.016667,180.0)
		visited[sprite.frame_index] = true
	check(sprite.animation == "run" and visited.size() == 48, "48 running poses observed at 60Hz")
	check(sprite.facing_right and not sprite.flip_h, "right motion faces right")
	sprite.advance_ground(0.016667,-180.0)
	check(not sprite.facing_right and sprite.flip_h, "left uses same atlas mirrored")
	visited.clear()
	for i in 240:
		sprite.advance_ground(0.016667,0.0)
		visited[sprite.frame_index] = true
	check(sprite.animation == "idle" and visited.size() == 16, "16 breathing / idle poses")
	visited.clear()
	for i in range(151):
		sprite.show_jump(lerpf(-380,380,float(i)/150),-380,180)
		visited[sprite.frame_index] = true
	check(sprite.animation == "jump" and visited.size() == 15, "15 independent velocity-driven jump poses")
	check(sprite.frame_index == 14, "jump phase never loops")
	sprite.show_crouch(0.0,140)
	check(sprite.animation == "crouch" and sprite.frame_index == 0, "barrier crouch lowers on same tick")
	visited.clear()
	for i in 240:
		sprite.show_crouch(0.016667,140)
		visited[sprite.frame_index] = true
	check(visited.size() == 16, "16 crouch gait poses observed")
	sprite.show_emotion("celebrate")
	check(sprite.animation == "crouch", "standing emotion cannot override crouch")
	sprite.advance_ground(0.016667,180)
	check(sprite.animation == "run", "release crouch goes straight to run")
	for name in ["hurt","happy","worried","celebrate"]:
		sprite.show_emotion(name)
		check(sprite.animation == name, "expression starts immediately: " + name)
		visited.clear()
		for i in 60:
			if sprite.animation == name:
				visited[sprite.frame_index] = true
			sprite.advance_ground(0.016667,0)
		check(visited.size() == 3 and sprite.animation == "idle", "three frames then idle: " + name)
	sprite.show_emotion("hurt",1.25)
	sprite.show_jump(-100,-380,180)
	sprite.show_emotion("happy")
	check(sprite.animation == "jump", "jump cancels and blocks standing emotions")
	sprite.advance_ground(0.016667,180)
	check(sprite.animation == "run", "landing resumes gait without stale emotion")
	print("Sakura renderer: ",checks," checks, failures=",failed)
	# Release the looping music decoder before test-scene shutdown.
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit(1 if failed else 0)
