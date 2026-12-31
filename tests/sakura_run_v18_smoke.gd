extends SceneTree
## Actual gameplay scene with the new articulated sprite, and all raster cells.
var failures := 0
const Visual := preload("res://scripts/sakura_visual.gd")
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error("Gait: "+msg)
func run() -> void:
	var atlas := Visual.RUN_ATLAS.get_image()
	check(atlas.get_size() == Vector2i(2048,1536),"atlas size")
	var distinct := {}
	var contacts:=0
	var airborne:=0
	for i in 48:
		var cell := atlas.get_region(Rect2i(i%8*256,floori(float(i)/8)*256,256,256))
		var bounds := cell.get_used_rect()
		check(bounds.position.x>0 and bounds.end.x<256 and bounds.end.y<=240 and bounds.end.y>=209,"pose bounds "+str(i))
		if bounds.end.y>=239: contacts+=1
		if bounds.end.y<235: airborne+=1
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(cell.get_data())
		distinct[ctx.finish().hex_encode()] = true
	check(contacts>=16 and airborne>=12,"alternating stance and visible flight")
	check(distinct.size()==48,"48 independent rasters")
	var data := root.get_node("GameData")
	data.configure_run("endless",0)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	for i in 12:
		await physics_frame
	var actor = current_scene.player.get_node("Visual")
	check(actor.animation=="run" and actor.texture.atlas==Visual.RUN_ATLAS,"actual runner uses atlas")
	actor.apply_skin("mint")
	check(actor.material != null and actor.texture.atlas==Visual.RUN_ATLAS,"wardrobe shader on new atlas")
	check(actor._run_frames.size()==48,"all frames available")
	current_scene.queue_free()
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await create_timer(0.35).timeout
	print("Sakura gait: ",failures," failures")
	quit(int(failures>0))
